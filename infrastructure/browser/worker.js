// Off-main-thread Web Worker pool for kgpui wasm32-wasip1 worker modules.
// Bounded concurrency, FIFO scheduling, cancellation by jobId, crash recovery,
// and deterministic dispose() with zero post-cancel or post-dispose callbacks.
const WORKER_SOURCE = `
const encoder = new TextEncoder();
let cachedModule = null;

function runWasi(module, values, stdinText) {
    const args = ["kgpui-worker", ...values].map(v => encoder.encode(String(v) + "\\0"));
    const decoder = new TextDecoder();
    let output = "";
    let stderr = "";
    let remaining = stdinText ? encoder.encode(stdinText) : new Uint8Array();
    let instance;
    const memory = () => instance.exports.memory.buffer;
    const put = (a, v) => new DataView(memory()).setUint32(a, v, true);
    const get = a => new DataView(memory()).getUint32(a, true);
    const wasi = {
        args_sizes_get(count, bytes) {
            put(count, args.length);
            put(bytes, args.reduce((n, a) => n + a.length, 0));
            return 0;
        },
        args_get(argv, offset) {
            for (const arg of args) {
                put(argv, offset);
                new Uint8Array(memory(), offset, arg.length).set(arg);
                offset += arg.length;
                argv += 4;
            }
            return 0;
        },
        fd_write(fd, vectors, count, written) {
            if (fd !== 1 && fd !== 2) return 8;
            let size = 0;
            for (let i = 0; i < count; i++, vectors += 8) {
                const data = new Uint8Array(memory(), get(vectors), get(vectors + 4));
                const text = decoder.decode(data, { stream: true });
                if (fd === 2) stderr += text;
                else output += text;
                size += data.length;
            }
            put(written, size);
            return 0;
        },
        fd_read(fd, vectors, count, bytes) {
            if (fd !== 0) return 8;
            let size = 0;
            for (let i = 0; i < count && remaining.length; i++, vectors += 8) {
                const part = remaining.subarray(0, get(vectors + 4));
                new Uint8Array(memory(), get(vectors), part.length).set(part);
                remaining = remaining.subarray(part.length);
                size += part.length;
            }
            put(bytes, size);
            return 0;
        },
        fd_close: () => 8,
        fd_fdstat_get: () => 8,
        fd_seek: () => 70,
        poll_oneoff: () => 52,
        proc_exit(code) {
            const err = new Error("WASI exit " + code + (stderr ? ": " + stderr.trim() : ""));
            err.exitCode = code;
            throw err;
        },
    };
    instance = new WebAssembly.Instance(module, { wasi_snapshot_preview1: wasi });
    try {
        instance.exports._start();
    } catch (err) {
        if (err && err.exitCode === 0) return output + decoder.decode();
        throw err;
    }
    return output + decoder.decode();
}

self.onmessage = async ({ data }) => {
    if (data.type === "init") {
        cachedModule = data.module instanceof WebAssembly.Module
            ? data.module
            : await WebAssembly.compile(data.bytes);
        self.postMessage({ type: "ready" });
        return;
    }
    if (data.type === "run") {
        try {
            const output = runWasi(cachedModule, data.args || [], data.stdin || "");
            self.postMessage({ type: "done", id: data.id, output });
        } catch (err) {
            self.postMessage({ type: "error", id: data.id, message: err?.message || String(err) });
        }
    }
};
`;

export function createWorkerPool(wasmModuleOrBytes, { maxWorkers = 2 } = {}) {
    const limit = Math.max(1, Math.min(16, Math.floor(maxWorkers)));
    const blobUrl = URL.createObjectURL(new Blob([WORKER_SOURCE], { type: "text/javascript" }));
    const slots = [];
    const queue = [];
    const activeById = new Map();
    const canceled = new Set();
    let nextId = 1;
    let disposed = false;

    function spawnSlot() {
        const worker = new Worker(blobUrl);
        const slot = { worker, ready: false, busy: false, job: null };
        worker.onmessage = ({ data }) => {
            if (disposed) return;
            if (data.type === "ready") {
                slot.ready = true;
                pump();
                return;
            }
            const job = slot.job;
            slot.busy = false;
            slot.job = null;
            if (job) {
                activeById.delete(job.id);
                if (!canceled.delete(job.id)) {
                    if (data.type === "done") job.resolve(data.output);
                    else job.reject(new Error(data.message || "Worker job failed"));
                }
            }
            pump();
        };
        worker.onerror = err => {
            if (disposed) return;
            const job = slot.job;
            slot.busy = false;
            slot.job = null;
            worker.terminate();
            const idx = slots.indexOf(slot);
            if (idx >= 0) slots.splice(idx, 1);
            if (job) {
                activeById.delete(job.id);
                if (!canceled.delete(job.id)) {
                    job.reject(new Error(err?.message || "Worker crashed"));
                }
            }
            if (!disposed) {
                slots.push(spawnSlot());
                pump();
            }
        };
        if (wasmModuleOrBytes instanceof WebAssembly.Module) {
            worker.postMessage({ type: "init", module: wasmModuleOrBytes });
        } else {
            worker.postMessage({ type: "init", bytes: wasmModuleOrBytes });
        }
        return slot;
    }

    function pump() {
        if (disposed) return;
        while (queue.length > 0) {
            let slot = slots.find(s => s.ready && !s.busy);
            if (!slot) {
                if (slots.length < limit) slots.push(spawnSlot());
                return;
            }
            const job = queue.shift();
            if (canceled.delete(job.id)) continue;
            slot.busy = true;
            slot.job = job;
            activeById.set(job.id, { slot, job });
            slot.worker.postMessage({ type: "run", id: job.id, args: job.args, stdin: job.stdin });
        }
    }

    function submit(args = [], stdin = "") {
        const id = nextId++;
        if (disposed) {
            return { id, promise: Promise.reject(new Error("WorkerPool disposed")) };
        }
        const promise = new Promise((resolve, reject) => {
            queue.push({ id, args, stdin, resolve, reject });
            pump();
        });
        return { id, promise };
    }

    function cancel(id) {
        if (disposed) return false;
        const qIdx = queue.findIndex(j => j.id === id);
        if (qIdx >= 0) {
            const [job] = queue.splice(qIdx, 1);
            job.reject(new Error("Job canceled"));
            return true;
        }
        const active = activeById.get(id);
        if (active) {
            canceled.add(id);
            activeById.delete(id);
            active.job.reject(new Error("Job canceled"));
            return true;
        }
        return false;
    }

    function dispose() {
        if (disposed) return;
        disposed = true;
        while (queue.length > 0) {
            queue.shift().reject(new Error("WorkerPool disposed"));
        }
        for (const { job } of activeById.values()) {
            job.reject(new Error("WorkerPool disposed"));
        }
        activeById.clear();
        canceled.clear();
        for (const slot of slots) {
            slot.worker.terminate();
        }
        slots.length = 0;
        URL.revokeObjectURL(blobUrl);
    }

    function stats() {
        return {
            workers: slots.length,
            busy: slots.filter(s => s.busy).length,
            queued: queue.length,
            disposed,
        };
    }

    return { submit, cancel, dispose, stats };
}

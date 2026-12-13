// Browser host runtime for kgpui WASI (wasm32-wasip1) modules.
// Stream mode uses JS Promise Integration (WebAssembly.Suspending) to keep one
// persistent K runtime alive across browser events; hosts without JSPI fall
// back to one WASI command invocation per event.
const encoder = new TextEncoder();
const textDecoder = new TextDecoder();
let segmenter;

class WasiExitError extends Error {
    constructor(code) {
        super("WASI exit " + code);
        this.exitCode = code;
    }
}

export function ellipsize(ctx, text, width) {
    if (ctx.measureText(text).width <= width) return text;
    const mark = "…";
    if (ctx.measureText(mark).width > width) return "";
    segmenter ??= new Intl.Segmenter(undefined, { granularity: "grapheme" });
    const starts = Array.from(segmenter.segment(text), part => part.index);
    let lo = 0, hi = starts.length;
    while (lo + 1 < hi) {
        const mid = Math.floor((lo + hi) / 2);
        if (ctx.measureText(text.slice(0, starts[mid]) + mark).width <= width) lo = mid;
        else hi = mid;
    }
    return text.slice(0, starts[lo]) + mark;
}

// Return one byte per UTF-16 boundary, including the end sentinel.
// Only the K line breaker decides which candidates can become soft breaks.
let dictionary;
export function dictionaryBreaks(text) {
    if (!Intl.Segmenter) return "";
    dictionary ??= new Intl.Segmenter("und", { granularity: "word" });
    const hints = new Uint8Array(text.length + 1);
    for (const word of dictionary.segment(text)) {
        if (word.isWordLike) hints[word.index + word.segment.length] = 1;
    }
    let bytes = "";
    for (let i = 0; i < hints.length; i += 16384) {
        bytes += String.fromCharCode(...hints.subarray(i, i + 16384));
    }
    return btoa(bytes);
}

// Synchronous exchanges keep a single K invocation alive while the host
// answers measurement requests. No JS Promise Integration is required.
export function runMeasured(module, values, exchange) {
    return execute(module, values, null, null, exchange, null);
}

export function run(module, values, receive, paint, options = null) {
    return execute(module, values, receive, paint, null, options?.signal || null);
}

function execute(module, values, receive, paint, exchange, signal) {
    const args = ["kgpui", ...values].map(v => encoder.encode(v + "\0"));
    let output = "";
    // Separate streaming decoders so stderr never corrupts split UTF-8 on stdout.
    const stdoutDecoder = new TextDecoder();
    const stderrDecoder = new TextDecoder();
    const memory = () => instance.exports.memory.buffer;
    const put = (address, value) => new DataView(memory()).setUint32(address, value, true);
    const get = address => new DataView(memory()).getUint32(address, true);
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
                if (fd === 2) console.error(stderrDecoder.decode(data, { stream: true }));
                else output += stdoutDecoder.decode(data, { stream: true });
                size += data.length;
            }
            put(written, size);
            return 0;
        },
        fd_read: () => 8,
        fd_close: () => 8,
        fd_fdstat_get: () => 8,
        fd_seek: () => 70,
        poll_oneoff: () => 52,
        proc_exit(code) { throw new WasiExitError(code); },
    };
    let remaining = new Uint8Array();
    let reading = false;
    function transfer(vectors, count, bytes) {
        let size = 0;
        for (let i = 0; i < count && remaining.length; i++, vectors += 8) {
            const part = remaining.subarray(0, get(vectors + 4));
            new Uint8Array(memory(), get(vectors), part.length).set(part);
            remaining = remaining.subarray(part.length);
            size += part.length;
        }
        put(bytes, size);
        return 0;
    }
    if (exchange) {
        wasi.fd_read = (fd, vectors, count, bytes) => {
            if (fd !== 0) return 8;
            if (!remaining.length) {
                remaining = encoder.encode(exchange(output) + "\n");
                output = "";
            }
            return transfer(vectors, count, bytes);
        };
    } else if (receive) {
        wasi.fd_read = new WebAssembly.Suspending(async (fd, vectors, count, bytes) => {
            if (fd !== 0) return 8;
            if (reading) throw new Error("Concurrent WASI fd_read");
            reading = true;
            try {
                if (output) {
                    const frame = output;
                    output = "";
                    if (!signal?.aborted) paint(frame);
                }
                if (signal?.aborted) {
                    remaining = new Uint8Array();
                    return transfer(vectors, count, bytes);
                }
                if (!remaining.length) {
                    const next = await receive();
                    remaining = !signal?.aborted && next ? next : new Uint8Array();
                }
                return transfer(vectors, count, bytes);
            } finally {
                reading = false;
            }
        });
    }
    const instance = new WebAssembly.Instance(module, { wasi_snapshot_preview1: wasi });
    if (receive) {
        return WebAssembly.promising(instance.exports._start)().then(
            () => {
                const tail = output + stdoutDecoder.decode();
                output = "";
                if (tail && !signal?.aborted) paint(tail);
            },
            err => {
                if (err instanceof WasiExitError && err.exitCode === 0) {
                    const tail = output + stdoutDecoder.decode();
                    output = "";
                    if (tail && !signal?.aborted) paint(tail);
                    return;
                }
                throw err;
            },
        );
    }
    try {
        instance.exports._start();
    } catch (err) {
        if (!(err instanceof WasiExitError && err.exitCode === 0)) throw err;
    }
    return output + stdoutDecoder.decode();
}

export function decodeText(field = "") {
    if (!field || field === "-") return "";
    return textDecoder.decode(Uint8Array.from(atob(field), c => c.charCodeAt(0)));
}

export function decodeBytes(field = "") {
    if (!field || field === "-") return new Uint8Array();
    return Uint8Array.from(atob(field), c => c.charCodeAt(0));
}

export function encodeText(text = "") {
    if (!text) return "-";
    const bytes = encoder.encode(text);
    let raw = "";
    for (let i = 0; i < bytes.length; i += 16384) {
        raw += String.fromCharCode(...bytes.subarray(i, i + 16384));
    }
    return btoa(raw);
}

// Dispatch a WASM -> host platform command line emitted by browser_platform.k.
export function applyPlatformCommand(line, handlers = {}) {
    if (line.startsWith("cursor ")) {
        handlers.onCursor?.(line.slice(7));
        return true;
    }
    if (line.startsWith("ime_rect ")) {
        const [x, y, w, h] = line.slice(9).split(" ").map(Number);
        handlers.onImeRect?.({ x, y, w, h });
        return true;
    }
    if (line.startsWith("clipboard ")) {
        handlers.onClipboard?.(decodeText(line.slice(10)));
        return true;
    }
    if (line.startsWith("title ")) {
        handlers.onTitle?.(decodeText(line.slice(6)));
        return true;
    }
    return false;
}

// Bind browser platform services (viewport ResizeObserver, color-scheme
// appearance, reduced motion, latched-field IME composition + candidate rect,
// monotonic clipboard read/write, OS file drop, and CSS cursor sync).
export function bindPlatform({ canvas, imeInput = null, onEvent, onClipboard = null, getImeField = () => 0 }) {
    const cleanups = [];
    let hostClipSeq = 0;
    const coords = e => {
        const box = canvas.getBoundingClientRect();
        return [Math.floor(e.clientX - box.left), Math.floor(e.clientY - box.top)];
    };

    if (typeof ResizeObserver === "function") {
        const ro = new ResizeObserver(() => {
            const w = Math.max(1, Math.round(canvas.clientWidth));
            const h = Math.max(1, Math.round(canvas.clientHeight));
            const scale = Math.min(8, Math.max(0.25, window.devicePixelRatio || 1));
            onEvent(`resize ${w} ${h} ${scale}`);
        });
        ro.observe(canvas);
        cleanups.push(() => ro.disconnect());
    }

    const darkQuery = matchMedia("(prefers-color-scheme: dark)");
    const onScheme = () => onEvent("appearance " + (darkQuery.matches ? "1" : "0"));
    darkQuery.addEventListener("change", onScheme);
    cleanups.push(() => darkQuery.removeEventListener("change", onScheme));

    const motionQuery = matchMedia("(prefers-reduced-motion: reduce)");
    const onMotion = () => onEvent("motion " + (motionQuery.matches ? "1" : "0"));
    motionQuery.addEventListener("change", onMotion);
    cleanups.push(() => motionQuery.removeEventListener("change", onMotion));

    if (imeInput) {
        // Latch the owning field ID at compositionstart so focus changes mid-IME
        // cannot redirect preedit/commit onto a different field.
        let activeImeField = 0;
        const onStart = () => {
            activeImeField = getImeField();
            onEvent(`ime_start ${activeImeField}`);
        };
        const onUpdate = e => {
            const fid = activeImeField || getImeField();
            onEvent(`ime_preedit ${fid} ${encodeText(e.data || "")}`);
        };
        const onEnd = e => {
            const fid = activeImeField || getImeField();
            activeImeField = 0;
            onEvent(`ime_commit ${fid} ${encodeText(e.data || "")}`);
        };
        const onBlur = () => {
            activeImeField = 0;
            onEvent("ime_cancel");
        };
        imeInput.addEventListener("compositionstart", onStart);
        imeInput.addEventListener("compositionupdate", onUpdate);
        imeInput.addEventListener("compositionend", onEnd);
        imeInput.addEventListener("blur", onBlur);
        cleanups.push(() => {
            imeInput.removeEventListener("compositionstart", onStart);
            imeInput.removeEventListener("compositionupdate", onUpdate);
            imeInput.removeEventListener("compositionend", onEnd);
            imeInput.removeEventListener("blur", onBlur);
        });
    }

    let draggingFiles = false;
    const onDragEnter = e => {
        if (!e.dataTransfer) return;
        e.preventDefault();
        if (!draggingFiles) {
            draggingFiles = true;
            const [x, y] = coords(e);
            onEvent(`file_enter ${x} ${y}`);
        }
    };
    const onDragOver = e => {
        if (!e.dataTransfer) return;
        e.preventDefault();
        const [x, y] = coords(e);
        onEvent(`file_move ${x} ${y}`);
    };
    const onDragLeave = e => {
        if (!draggingFiles) return;
        if (e.relatedTarget && canvas.contains(e.relatedTarget)) return;
        draggingFiles = false;
        onEvent("file_leave");
    };
    const onDrop = e => {
        if (!e.dataTransfer) return;
        e.preventDefault();
        draggingFiles = false;
        const [x, y] = coords(e);
        const names = Array.from(e.dataTransfer.files || []).slice(0, 256).map(f => encodeText(f.name || "file"));
        onEvent(`file_drop ${x} ${y} ${names.length}${names.length ? " " + names.join(" ") : ""}`);
    };
    canvas.addEventListener("dragenter", onDragEnter);
    canvas.addEventListener("dragover", onDragOver);
    canvas.addEventListener("dragleave", onDragLeave);
    canvas.addEventListener("drop", onDrop);
    cleanups.push(() => {
        canvas.removeEventListener("dragenter", onDragEnter);
        canvas.removeEventListener("dragover", onDragOver);
        canvas.removeEventListener("dragleave", onDragLeave);
        canvas.removeEventListener("drop", onDrop);
    });

    async function requestClipboardRead(reader = () => navigator.clipboard.readText()) {
        const seq = ++hostClipSeq;
        try {
            const text = await reader();
            if (seq === hostClipSeq) onEvent(`clip_read ${seq} ${encodeText(text || "")}`);
            return true;
        } catch {
            return false;
        }
    }

    function applyCommand(line) {
        return applyPlatformCommand(line, {
            onCursor(css) { canvas.style.cursor = css; },
            onImeRect({ x, y, w, h }) {
                if (!imeInput) return;
                imeInput.style.left = x + "px";
                imeInput.style.top = y + "px";
                imeInput.style.width = Math.max(1, w) + "px";
                imeInput.style.height = Math.max(1, h) + "px";
            },
            onClipboard(text) {
                hostClipSeq++;
                onClipboard?.(text);
                if (navigator.clipboard?.writeText) navigator.clipboard.writeText(text).catch(() => {});
            },
            onTitle(text) { document.title = text; },
        });
    }

    return {
        applyCommand,
        requestClipboardRead,
        dispose() {
            hostClipSeq++;
            for (const fn of cleanups) fn();
            cleanups.length = 0;
        },
    };
}

function draw(ctx, fields, seconds, font) {
    const left = +fields[0], top = +fields[1], cw = +fields[2], ch = +fields[3];
    const x = +fields[4], y = +fields[5], w = +fields[6], h = +fields[7];
    const r = +fields[8], g = +fields[9], b = +fields[10];
    const kind = fields[11];
    const radius = +fields[12];
    const bounded = kind === "fill" || kind === "image" || kind === "gradient" || kind === "ellipse";
    const needsClip = !bounded || left > x || top > y || left + cw < x + w || top + ch < y + h;
    ctx.save();
    ctx.globalAlpha *= fields.opacity ?? 1;
    if (needsClip) {
        ctx.beginPath();
        ctx.rect(left, top, cw, ch);
        ctx.clip();
    }
    const rgb = `rgb(${r},${g},${b})`;
    ctx.fillStyle = ctx.strokeStyle = rgb;
    ctx.beginPath();
    switch (kind) {
        case "image":
            ctx.drawImage(fields[12], x, y, w, h);
            break;
        case "path": {
            const period = +fields[13];
            ctx.translate(x + w / 2, y + h / 2);
            if (period > 0) ctx.rotate((seconds % period) * 2 * Math.PI / period);
            ctx.moveTo(+fields[14], +fields[15]);
            for (let i = 16; i < fields.length; i += 2) {
                ctx.lineTo(+fields[i], +fields[i + 1]);
            }
            if (radius > 0) {
                ctx.lineWidth = radius;
                ctx.stroke();
            } else ctx.fill();
            break;
        }
        case "gradient": {
            const vertical = +fields[15];
            const gradient = ctx.createLinearGradient(x, y, vertical ? x : x + w, vertical ? y + h : y);
            gradient.addColorStop(0, rgb);
            gradient.addColorStop(1, `rgb(${+fields[12]},${+fields[13]},${+fields[14]})`);
            ctx.fillStyle = gradient;
            ctx.fillRect(x, y, w, h);
            break;
        }
        case "text":
            ctx.direction = fields[16] === "1" ? "rtl" : "ltr";
            ctx.font = +fields[13] > 0 ? font.replace(/[0-9.]+px/, fields[13] + "px") : font;
            if (fields[17]) {
                ctx.font = fields[17] + " " + ctx.font.replace(/^(?:normal|bold|[0-9]+)\s+/, "");
            }
            ctx.textAlign = fields[14] === "1" ? "left" : fields[14] === "2" ? "right" : "center";
            ctx.textBaseline = "middle";
            ctx.fillText(
                fields[15] === "1" ? ellipsize(ctx, fields[12], w) : fields[12],
                fields[14] === "1" ? x : fields[14] === "2" ? x + w : x + w / 2,
                y + h / 2,
            );
            break;
        case "fill":
            ctx.roundRect(x, y, w, h, radius);
            ctx.fill();
            break;
        case "stroke":
            ctx.roundRect(x, y, w, h, radius);
            ctx.lineWidth = Number(fields[13]);
            ctx.stroke();
            break;
        case "ellipse":
            ctx.ellipse(x + w / 2, y + h / 2, w / 2, h / 2, 0, 0, Math.PI * 2);
            ctx.fill();
            break;
        case "line":
            ctx.lineWidth = radius;
            ctx.moveTo(x, y);
            ctx.lineTo(x + w, y + h);
            ctx.stroke();
            break;
        default:
            throw new Error("Unknown paint operation " + kind);
    }
    ctx.restore();
}

export function textBaseline(ctx, font, height) {
    ctx.save();
    try {
        ctx.font = font;
        ctx.textBaseline = "alphabetic";
        const top = ctx.measureText("H").actualBoundingBoxAscent;
        ctx.textBaseline = "middle";
        return height / 2 + top - ctx.measureText("H").actualBoundingBoxAscent;
    } finally {
        ctx.restore();
    }
}

export function createPainter(canvas, font = "14px system-ui") {
    const ctx = canvas.getContext("2d");
    const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
    let display = [];
    let animated = false;
    let request = 0;
    let logicalWidth = canvas.clientWidth || canvas.width || 1;
    let logicalHeight = canvas.clientHeight || canvas.height || 1;
    const textures = new Map();
    const assets = new Map();
    const pending = new Map();
    let disposed = false;

    // Enforce monotonic versions matching verification/BrowserAssetCache.tla:
    // an older version can never downgrade a committed or pending newer version.
    async function loadAsset(key, version, url) {
        if (disposed) return false;
        key = String(key);
        const verNum = Number(version);
        version = String(version);
        const cur = assets.get(key);
        if (cur?.version === version) {
            const prevPending = pending.get(key);
            if (prevPending) {
                prevPending.image.src = "";
                pending.delete(key);
            }
            return true;
        }
        const curNum = cur ? Number(cur.version) : -Infinity;
        const pend = pending.get(key);
        const pendNum = pend ? Number(pend.version) : -Infinity;
        if (Number.isFinite(verNum) && (verNum <= curNum || verNum <= pendNum)) {
            return false;
        }
        if (pend) pend.image.src = "";
        const image = new Image();
        const entry = { version, image };
        pending.set(key, entry);
        image.src = url;
        try {
            await image.decode();
            if (disposed || pending.get(key) !== entry) return false;
            assets.set(key, { version, image });
            return true;
        } catch {
            return false;
        } finally {
            if (pending.get(key) === entry) pending.delete(key);
        }
    }

    function unloadAsset(key) {
        key = String(key);
        const pend = pending.get(key);
        if (pend) {
            pend.image.src = "";
            pending.delete(key);
        }
        return assets.delete(key);
    }

    function ensureTexture(key, width, height, rgba) {
        if (!textures.has(key)) {
            const source = document.createElement("canvas");
            source.width = width;
            source.height = height;
            const image = new ImageData(rgba, width, height);
            source.getContext("2d").putImageData(image, 0, 0);
            textures.set(key, source);
        }
        return textures.get(key);
    }

    function texture(fields) {
        const key = fields.slice(12, 16).join("/");
        if (!textures.has(key)) {
            const w = Number(fields[14]);
            const h = Number(fields[15]);
            const rgba = Uint8ClampedArray.from(atob(fields[16]), c => c.charCodeAt(0));
            ensureTexture(key, w, h, rgba);
        }
        return key;
    }

    function prepareSurface() {
        logicalWidth = canvas.clientWidth || canvas.width || 1;
        logicalHeight = canvas.clientHeight || canvas.height || 1;
        const ratio = window.devicePixelRatio || 1;
        const pw = Math.max(1, Math.round(logicalWidth * ratio));
        const ph = Math.max(1, Math.round(logicalHeight * ratio));
        if (canvas.width !== pw || canvas.height !== ph) {
            canvas.width = pw;
            canvas.height = ph;
        }
        ctx.setTransform(ratio, 0, 0, ratio, 0, 0);
    }

    function render(now) {
        if (disposed) return;
        ctx.clearRect(0, 0, logicalWidth, logicalHeight);
        const seconds = reducedMotion.matches ? 0 : now / 1000;
        for (const fields of display) draw(ctx, fields, seconds, font);
        if (animated && !reducedMotion.matches && !request) {
            request = requestAnimationFrame(time => { request = 0; render(time); });
        }
    }

    reducedMotion.onchange = () => render(performance.now());

    function present(commands) {
        if (disposed) return;
        prepareSurface();
        display = [];
        animated = false;
        const used = new Set();
        for (const command of commands) {
            if (!command || command.startsWith("button ")) continue;
            const fields = command.split(" ");
            if (fields[0] === "opacity") {
                fields.opacity = Number(fields[1]);
                fields.splice(0, 2);
            }
            if (fields[11] === "path" && Number(fields[13]) > 0) animated = true;
            if (fields[11] === "text") fields[12] = decodeText(fields[12]);
            if (fields[11] === "asset") {
                const asset = assets.get(fields[12]);
                if (asset?.version !== fields[13]) continue;
                fields[11] = "image";
                fields[12] = asset.image;
                display.push(fields);
                continue;
            }
            if (fields[11] === "image") {
                const key = texture(fields);
                used.add(key);
                fields[12] = textures.get(key);
                fields.length = 13;
            }
            display.push(fields);
        }
        for (const key of textures.keys()) {
            if (!used.has(key)) textures.delete(key);
        }
        if (!animated && request) {
            cancelAnimationFrame(request);
            request = 0;
        }
        render(performance.now());
    }

    // Zero-string-split decoder for compact binary scene frames ("KGPB" v1)
    // emitted by browser::encode_scene_binary.
    function presentBinary(bytes) {
        if (disposed) return;
        if (!(bytes instanceof Uint8Array) || bytes.byteLength < 12) {
            throw new Error("Invalid KGPB header");
        }
        const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
        if (bytes[0] !== 0x4b || bytes[1] !== 0x47 || bytes[2] !== 0x50 || bytes[3] !== 0x42) {
            throw new Error("Invalid KGPB magic");
        }
        const version = view.getUint32(4, true);
        if (version !== 1) throw new Error("Unsupported KGPB version " + version);
        const count = view.getUint32(8, true);
        let pos = 12;
        const need = n => { if (pos + n > bytes.byteLength) throw new Error("Truncated KGPB frame"); };

        const nextDisplay = [];
        let nextAnimated = false;
        const used = new Set();

        for (let i = 0; i < count; i++) {
            need(40);
            const cx = view.getFloat32(pos, true);
            const cy = view.getFloat32(pos + 4, true);
            const cw = view.getFloat32(pos + 8, true);
            const ch = view.getFloat32(pos + 12, true);
            const x = view.getFloat32(pos + 16, true);
            const y = view.getFloat32(pos + 20, true);
            const w = view.getFloat32(pos + 24, true);
            const h = view.getFloat32(pos + 28, true);
            const opacity = view.getFloat32(pos + 32, true);
            const r = bytes[pos + 36];
            const g = bytes[pos + 37];
            const b = bytes[pos + 38];
            const tag = bytes[pos + 39];
            pos += 40;
            const fields = [cx, cy, cw, ch, x, y, w, h, r, g, b];
            fields.opacity = opacity;

            switch (tag) {
                case 0: { // Fill
                    need(4);
                    fields.push("fill", view.getFloat32(pos, true));
                    pos += 4;
                    break;
                }
                case 1: { // Stroke
                    need(8);
                    fields.push("stroke", view.getFloat32(pos, true), view.getFloat32(pos + 4, true));
                    pos += 8;
                    break;
                }
                case 2: { // Ellipse
                    fields.push("ellipse");
                    break;
                }
                case 3: { // Line
                    need(4);
                    fields.push("line", view.getFloat32(pos, true));
                    pos += 4;
                    break;
                }
                case 4: { // Gradient
                    need(4);
                    fields.push("gradient", bytes[pos], bytes[pos + 1], bytes[pos + 2], bytes[pos + 3]);
                    pos += 4;
                    break;
                }
                case 5: { // Path
                    need(12);
                    const pw = view.getFloat32(pos, true);
                    const period = view.getFloat32(pos + 4, true);
                    const pts = view.getUint32(pos + 8, true);
                    pos += 12;
                    if (pts < 2 || pts > 1048576) throw new Error("Invalid KGPB path");
                    need(pts * 8);
                    if (period > 0) nextAnimated = true;
                    fields.push("path", pw, period);
                    for (let p = 0; p < pts; p++) {
                        fields.push(view.getFloat32(pos, true), view.getFloat32(pos + 4, true));
                        pos += 8;
                    }
                    break;
                }
                case 6: { // Asset
                    need(16);
                    const key = String(view.getBigInt64(pos, true));
                    const ver = String(view.getBigInt64(pos + 8, true));
                    pos += 16;
                    const asset = assets.get(key);
                    if (asset?.version !== ver) continue;
                    fields.push("image", asset.image);
                    break;
                }
                case 7: { // Image
                    need(24);
                    const key = String(view.getBigInt64(pos, true));
                    const ver = String(view.getBigInt64(pos + 8, true));
                    const iw = view.getUint32(pos + 16, true);
                    const ih = view.getUint32(pos + 20, true);
                    pos += 24;
                    if (iw === 0 || ih === 0 || iw > 16384 || ih > 16384) throw new Error("Invalid KGPB image size");
                    const byteLen = iw * ih * 4;
                    need(byteLen);
                    const texKey = `${key}/${ver}/${iw}/${ih}`;
                    let tex = textures.get(texKey);
                    if (!tex) {
                        const rgba = bytes.buffer instanceof ArrayBuffer
                            ? new Uint8ClampedArray(bytes.buffer, bytes.byteOffset + pos, byteLen)
                            : new Uint8ClampedArray(bytes.subarray(pos, pos + byteLen));
                        tex = ensureTexture(texKey, iw, ih, rgba);
                    }
                    pos += byteLen;
                    used.add(texKey);
                    fields.push("image", tex);
                    break;
                }
                case 8: { // Text
                    need(11);
                    const size = view.getFloat32(pos, true);
                    const flags = bytes[pos + 4];
                    const weight = view.getUint16(pos + 5, true);
                    const len = view.getUint32(pos + 7, true);
                    pos += 11;
                    need(len);
                    const text = textDecoder.decode(bytes.subarray(pos, pos + len));
                    pos += len;
                    const align = (flags & 1) ? "1" : (flags & 2) ? "2" : "0";
                    const ellipsis = (flags & 4) ? "1" : "0";
                    const rtl = (flags & 8) ? "1" : "0";
                    fields.push("text", text, size, align, ellipsis, rtl, weight ? String(weight) : "");
                    break;
                }
                default:
                    throw new Error("Unknown KGPB tag " + tag);
            }
            nextDisplay.push(fields);
        }
        prepareSurface();
        display = nextDisplay;
        animated = nextAnimated;
        for (const key of textures.keys()) {
            if (!used.has(key)) textures.delete(key);
        }
        if (!animated && request) {
            cancelAnimationFrame(request);
            request = 0;
        }
        render(performance.now());
    }

    function dispose() {
        disposed = true;
        for (const pend of pending.values()) pend.image.src = "";
        assets.clear();
        pending.clear();
        textures.clear();
        display = [];
        cancelAnimationFrame(request);
        request = 0;
        reducedMotion.onchange = null;
    }

    function stats() {
        return { textures: textures.size, assets: assets.size, pending: pending.size, disposed };
    }

    return { present, presentBinary, dispose, loadAsset, unloadAsset, stats };
}

function patchElement(cur, next) {
    // Sync attributes without destroying the DOM node identity.
    for (const attr of Array.from(cur.attributes)) {
        if (!next.hasAttribute(attr.name)) cur.removeAttribute(attr.name);
    }
    for (const attr of Array.from(next.attributes)) {
        if (cur.getAttribute(attr.name) !== attr.value) cur.setAttribute(attr.name, attr.value);
    }
    if (cur.tagName === "INPUT" || cur.tagName === "TEXTAREA") {
        if (document.activeElement !== cur && cur.value !== next.value) cur.value = next.value;
        return;
    }
    reconcileChildren(cur, next);
}

function reconcileChildren(parent, nextParent) {
    const existingById = new Map();
    for (const child of Array.from(parent.children)) {
        if (child.id) existingById.set(child.id, child);
    }
    const nextNodes = Array.from(nextParent.childNodes);
    let cursor = parent.firstChild;
    for (const target of nextNodes) {
        if (target.nodeType === 1) {
            const match = target.id ? existingById.get(target.id) : null;
            if (match && match.tagName === target.tagName) {
                patchElement(match, target);
                if (match !== cursor) parent.insertBefore(match, cursor);
                else cursor = cursor.nextSibling;
                existingById.delete(target.id);
                continue;
            }
            const clone = target.cloneNode(true);
            parent.insertBefore(clone, cursor);
        } else if (target.nodeType === 3) {
            if (cursor && cursor.nodeType === 3) {
                if (cursor.textContent !== target.textContent) cursor.textContent = target.textContent;
                cursor = cursor.nextSibling;
            } else {
                parent.insertBefore(document.createTextNode(target.textContent), cursor);
            }
        }
    }
    while (cursor) {
        const next = cursor.nextSibling;
        parent.removeChild(cursor);
        cursor = next;
    }
}

// Mount HTML emitted by browser::Accessibility.publish using keyed incremental
// DOM patching so unchanged controls keep DOM node identity, focus, and clicks.
export function mountAccessibility(container, onAction) {
    const send = (node, op) => {
        if (!node?.dataset?.node) return;
        const { window: win, epoch, node: id } = node.dataset;
        onAction([win, epoch, id, op].join(" "));
    };
    const onClick = ({ target }) => {
        if (target.matches("button")) send(target, "press");
    };
    const onInput = ({ target }) => {
        if (target.type === "range" || target.type === "number") send(target, "number " + target.value);
        else if (target.matches("input, textarea")) {
            send(target, "value " + encodeText(target.value));
        }
    };
    container.addEventListener("click", onClick);
    container.addEventListener("input", onInput);
    let lastHtml = null;
    return {
        update(html, restoreFocus = false) {
            if (html !== lastHtml) {
                lastHtml = html;
                const tpl = document.createElement("template");
                tpl.innerHTML = html;
                reconcileChildren(container, tpl.content);
            }
            if (restoreFocus) {
                const target = container.querySelector("[data-focused]");
                if (target && document.activeElement !== target) target.focus();
            }
        },
        dispose() {
            lastHtml = null;
            container.removeEventListener("click", onClick);
            container.removeEventListener("input", onInput);
            container.innerHTML = "";
        },
    };
}

// Convert a primary touch to an ordinary press or a scroll. A pointer remains
// captured until up or cancellation. Raw touch events match the SDL recognizer.
export function bindPointer(canvas, group, emit) {
    const fingers = new Set();
    let pointer = null;
    const coords = e => {
        const box = canvas.getBoundingClientRect();
        return [Math.floor(e.clientX - box.left), Math.floor(e.clientY - box.top)];
    };
    canvas.onpointerdown = e => {
        const touch = e.pointerType === "touch";
        if (e.button !== 0 || pointer !== null || (!touch && (fingers.size || !e.isPrimary))) return;
        group.focus();
        canvas.setPointerCapture(e.pointerId);
        if (touch) {
            fingers.add(e.pointerId);
            emit(10, ...coords(e), e.pointerId);
        } else {
            pointer = e.pointerId;
            emit(1, ...coords(e), 0);
        }
    };
    canvas.onpointermove = canvas.onpointerleave = e => {
        if (fingers.has(e.pointerId)) {
            if (e.type === "pointermove") emit(11, ...coords(e), e.pointerId);
        } else if (!fingers.size && e.pointerType !== "touch" && e.isPrimary &&
            (pointer === null || pointer === e.pointerId)) {
            emit(0, ...coords(e), 0);
        }
    };
    canvas.onpointerup = e => {
        if (fingers.delete(e.pointerId)) emit(12, ...coords(e), e.pointerId);
        else if (pointer === e.pointerId && e.button === 0) {
            pointer = null;
            emit(2, ...coords(e), 0);
        }
    };
    canvas.onpointercancel = canvas.onlostpointercapture = e => {
        if (fingers.delete(e.pointerId)) emit(13, -1, -1, e.pointerId);
        else if (pointer === e.pointerId) {
            pointer = null;
            emit(6, -1, -1, 0);
        }
    };
    group.onblur = () => {
        fingers.clear();
        pointer = null;
        emit(6, -1, -1, 0);
    };
    canvas.onwheel = e => {
        const scale = e.deltaMode === 1 ? 16 : e.deltaMode === 2 ? canvas.clientHeight : 1;
        emit(0, ...coords(e), Math.round(e.deltaY * scale));
        e.preventDefault();
    };
    return {
        dispose() {
            canvas.onpointerdown = null;
            canvas.onpointermove = null;
            canvas.onpointerleave = null;
            canvas.onpointerup = null;
            canvas.onpointercancel = null;
            canvas.onlostpointercapture = null;
            canvas.onwheel = null;
            group.onblur = null;
            fingers.clear();
            pointer = null;
        },
    };
}

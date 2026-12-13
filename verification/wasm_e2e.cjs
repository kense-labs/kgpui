// Full Enterprise GA WASM + Chromium E2E test driver for kgpui.
// Verifies:
// 1. Native vs wasm32-wasip1 byte-for-byte parity on full interactive trace
// 2. Real Chromium Canvas 2D pixel readback (1x + HiDPI 2x) + BoxShadow +
//    ARIA DOM + CDP Accessibility tree in BOTH JSPI stream mode (1 instance)
//    and command fallback mode
// 3. All 10 GPUI subsystems + ALL browser platform bridges:
//    IME composition & blur cancel + ime_rect clamping, monotonic clipboard,
//    OS file drop, multi-touch pinch/rotate/cancel (CDP), wheel scroll,
//    CSS cursor sync, prefers-color-scheme, prefers-reduced-motion,
//    ResizeObserver, runMeasured text measurement, texture GC, async Asset
//    race rejection, dispose(), AND real Chromium Web Worker pool (parallel
//    WASM jobs, cancellation, crash recovery, dispose).
const assert = require("node:assert/strict");
const { execFileSync } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");

const [targetDir, rootDir] = process.argv.slice(2);
assert.ok(targetDir && rootDir, "usage: node verification/wasm_e2e.cjs <targetDir> <rootDir>");

function runWasi(wasmPath, args = []) {
    return execFileSync(process.execPath, [
        "-e",
        `const {WASI}=require("node:wasi"),fs=require("node:fs");` +
        `const a=JSON.parse(process.argv[1]);` +
        `const w=new WASI({version:"preview1",args:a});` +
        `const m=new WebAssembly.Module(fs.readFileSync(a[0]));` +
        `process.exitCode=w.start(new WebAssembly.Instance(m,{wasi_snapshot_preview1:w.wasiImport}));`,
        JSON.stringify([wasmPath, ...args]),
    ], { encoding: "utf8" });
}

// 1x1 solid green PNG (RGB 0, 255, 0) for fresh async asset v2.
const GREEN_PNG = Buffer.from(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNg+M8AAAICAQB7V4+fAAAAAElFTkSuQmCC",
    "base64",
);
// 1x1 solid red PNG (RGB 255, 0, 0) for stale asset v1 (must never render).
const RED_PNG = Buffer.from(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC",
    "base64",
);

const TRACE_EVENTS = [
    "down 300 100",
    "move 20 25",
    "down 20 25",
    "move 180 42",
    "move 320 60",
    "up 320 60",
    "down 180 60",
    "up 180 60",
    "key 71",
    "key 71",
    "ime_start 11",
    "ime_preedit 11 emhvbmc=",
    "ime_commit 11 5Lit5paH",
    "clip_write aGVsbG8td2FzbQ==",
    "clip_read 1 c3RhbGU=",
    "file_enter 320 60",
    "file_move 320 60",
    "file_drop 320 60 2 cmVwb3J0LnBkZg== 6K6+6K6h56i/LnBuZw==",
    "wheel 180 60 40",
    "down 175 150",
    "up 175 150",
    "dom 9 1 15 press",
    "dom 9 23 15 press",
    "hideimg",
];

function verifyNativeWasmTraceParity() {
    const nativeOut = execFileSync(path.join(targetDir, "wasm_e2e_native"), TRACE_EVENTS, { encoding: "utf8" });
    const wasmOut = runWasi(path.join(targetDir, "wasm_e2e.wasm"), TRACE_EVENTS);
    assert.equal(wasmOut, nativeOut, "wasm_e2e.wasm output diverged from native binary");
    assert.ok(wasmOut.includes("STATE 1 1 901 1 1 1 15 25\n"), `Unexpected state: ${wasmOut.split("\n")[0]}`);
    assert.ok(wasmOut.includes("PLAT 400 260 40 2 1 1 0 100 0 0\n"), "Unexpected platform state line");
    assert.ok(wasmOut.includes("TEXT 5Lit5paH\n"), "IME committed UTF-8 text missing");
    assert.ok(wasmOut.includes("CLIP aGVsbG8td2FzbQ==\n"), "Clipboard text missing");
    console.log("Native vs wasm32-wasip1 full interactive + platform trace parity passed");
}

async function verifyChromiumHost() {
    const { chromium } = require("playwright");
    const hostJs = fs.readFileSync(path.join(rootDir, "infrastructure", "browser", "host.js"));
    const workerJs = fs.readFileSync(path.join(rootDir, "infrastructure", "browser", "worker.js"));
    const wasmBytes = fs.readFileSync(path.join(targetDir, "wasm_e2e.wasm"));
    const workerWasmBytes = fs.readFileSync(path.join(targetDir, "wasm_worker.wasm"));

    const pageHtml = `<!doctype html>
<meta charset="utf-8">
<style>
  html, body { margin: 0; padding: 0; overflow: hidden; background: #000; }
  #stage { position: relative; width: 100vw; height: 100vh; }
  canvas { display: block; width: 100%; height: 100%; }
  #ax { position: absolute; inset: 0; pointer-events: none; opacity: 0.01; }
  #ax * { pointer-events: none; }
  #ime { position: absolute; left: 0; top: 0; width: 1px; height: 1px; opacity: 0.01; }
</style>
<div id="stage">
  <canvas id="cv" width="400" height="260" tabindex="0"></canvas>
  <input id="ime" type="text" aria-label="IME Proxy">
  <div id="ax"></div>
</div>
<script type="module">
import { run, runMeasured, createPainter, mountAccessibility, bindPlatform, bindPointer, ellipsize, dictionaryBreaks, textBaseline, encodeText, decodeText, decodeBytes } from "./host.js";
import { createWorkerPool } from "./worker.js";

const canvas = document.getElementById("cv");
const imeInput = document.getElementById("ime");
const axRoot = document.getElementById("ax");
const painter = createPainter(canvas, "500 14px system-ui");
const binCanvas = document.createElement("canvas");
binCanvas.style.cssText = "position:fixed;left:-9999px;top:0;width:400px;height:260px";
document.body.appendChild(binCanvas);
const binPainter = createPainter(binCanvas, "500 14px system-ui");
const module = await WebAssembly.compileStreaming(fetch("./wasm_e2e.wasm"));
const useStream = typeof WebAssembly.Suspending === "function" && typeof WebAssembly.promising === "function";
canvas.dataset.runtime = useStream ? "stream" : "command";

// Verify synchronous runMeasured host <-> WASM text measurement exchange.
const ctx = canvas.getContext("2d");
ctx.font = "500 14px system-ui";
const measuredOut = runMeasured(module, ["measure"], req => {
    const text = req.trim().replace(/^MEASURE /, "");
    return String(Math.round(ctx.measureText(text).width));
});
window.measuredOut = measuredOut.trim();

// Verify async loadAsset race + strict monotonic downgrade rejection!
const stalePromise = painter.loadAsset(9, 1, "./stale.png");
const freshPromise = painter.loadAsset(9, 2, "./fresh.png");
const [freshOk, staleOk] = await Promise.all([freshPromise, stalePromise]);
const downgradeOk = await painter.loadAsset(9, 1, "./stale.png");
await binPainter.loadAsset(9, 2, "./fresh.png");
window.assetRace = { freshOk, staleOk, downgradeOk };

const encoder = new TextEncoder();
const abortController = new AbortController();
const history = [];
const queue = [];
let waiter = null;
let frameCount = 0;
let lastBinBytes = null;
window.emittedClipboard = [];
window.postAbortPaints = 0;
let currentFocus = 0;

const plat = bindPlatform({
    canvas,
    imeInput,
    onEvent: line => sendEvent(line),
    onClipboard: text => window.emittedClipboard.push(text),
    getImeField: () => currentFocus || 11,
});

function applyOutput(text) {
    if (abortController.signal.aborted) {
        window.postAbortPaints++;
        return;
    }
    const lines = text.trimEnd().split("\\n");
    const commands = [];
    for (const l of lines) {
        if (!l || l === "END") continue;
        if (l.startsWith("STATE ")) {
            canvas.dataset.state = l.slice(6);
            currentFocus = Number(l.slice(6).split(" ")[6]);
        } else if (l.startsWith("PLAT ")) {
            canvas.dataset.plat = l.slice(5);
        } else if (l.startsWith("TEXT ")) {
            canvas.dataset.text = decodeText(l.slice(5));
        } else if (l.startsWith("CLIP ")) {
            canvas.dataset.clip = decodeText(l.slice(5));
        } else if (l.startsWith("ARIA ")) {
            ax.update(decodeText(l.slice(5)));
        } else if (l.startsWith("BIN ")) {
            lastBinBytes = decodeBytes(l.slice(4));
        } else if (plat.applyCommand(l)) {
            continue;
        } else {
            commands.push(l);
        }
    }
    painter.present(commands);
    if (lastBinBytes) binPainter.presentBinary(lastBinBytes);
    frameCount++;
    canvas.dataset.frames = String(frameCount);
    canvas.dataset.textures = String(painter.stats().textures);
}

window.compareBinaryPixels = () => {
    const a = canvas.getContext("2d").getImageData(0, 0, canvas.width, canvas.height).data;
    const b = binCanvas.getContext("2d").getImageData(0, 0, binCanvas.width, binCanvas.height).data;
    if (a.length !== b.length) return { equal: false, reason: "length" };
    for (let i = 0; i < a.length; i++) {
        if (a[i] !== b[i]) return { equal: false, index: i, a: a[i], b: b[i] };
    }
    return { equal: true, bytes: lastBinBytes?.byteLength || 0 };
};

function sendEvent(line) {
    if (useStream) {
        const bytes = encoder.encode(line + "\\n");
        if (waiter) {
            const resolve = waiter;
            waiter = null;
            resolve(bytes);
        } else {
            queue.push(bytes);
        }
    } else {
        history.push(line);
        applyOutput(run(module, history));
    }
}

const ax = mountAccessibility(axRoot, action => sendEvent("dom " + action));
window.sendEvent = sendEvent;
window.runWorkerPoolTest = async () => {
    const workerMod = await WebAssembly.compileStreaming(fetch("./wasm_worker.wasm"));
    const pool = createWorkerPool(workerMod, { maxWorkers: 2 });
    const j1 = pool.submit(["hash", "kgpui-wasm-ga"]);
    const j2 = pool.submit(["spin", "250000", "alpha"]);
    const j3 = pool.submit(["spin", "250000", "beta"]);
    const j4 = pool.submit(["spin", "250000", "cancelme"]);
    const cancelQueued = pool.cancel(j4.id);
    const canceledErr = await j4.promise.then(() => "unexpected", e => e.message);
    const [r1, r2, r3] = await Promise.all([j1.promise, j2.promise, j3.promise]);
    const statsAfterWork = pool.stats();

    // Hard-terminate an in-flight heavy job via cancel() and verify pool continues immediately!
    const heavy = pool.submit(["spin", "80000000", "runaway"]);
    await new Promise(r => setTimeout(r, 15));
    const cancelActive = pool.cancel(heavy.id);
    const activeCanceledErr = await heavy.promise.then(() => "unexpected", e => e.message);
    const afterCancelActive = await pool.submit(["hash", "post-cancel"]).promise;

    // 1) Normal WASI proc_exit trap error
    const trapJob = pool.submit(["trap"]);
    const trapErr = await trapJob.promise.then(() => "unexpected", e => e.message);
    // 2) Genuine uncaught worker.onerror crash + auto-respawn recovery!
    const crashJob = pool.submit(["__crash_worker__"]);
    const crashErr = await crashJob.promise.then(() => "unexpected", e => e.message);
    const afterCrash = await pool.submit(["hash", "recovered"]).promise;
    const statsAfterCrash = pool.stats();

    // 3) Invalid WASM bytes reject cleanly via init_error (zero deadlock!)
    const badPool = createWorkerPool(new Uint8Array([0, 1, 2, 3]), { maxWorkers: 1 });
    const initErr = await badPool.submit(["hash", "x"]).promise.then(() => "unexpected", e => e.message);
    badPool.dispose();

    // 4) Cancel unknown ID returns false, and dispose() rejects both active & queued jobs cleanly!
    const cancelUnknown = pool.cancel(999999);
    const dispPool = createWorkerPool(workerMod, { maxWorkers: 1 });
    const dActive = dispPool.submit(["spin", "80000000", "d1"]);
    const dQueued = dispPool.submit(["hash", "d2"]);
    await new Promise(r => setTimeout(r, 15));
    dispPool.dispose();
    const dActiveErr = await dActive.promise.then(() => "unexpected", e => e.message);
    const dQueuedErr = await dQueued.promise.then(() => "unexpected", e => e.message);

    // 5) Worker startup crash before ready rejects queued jobs without infinite respawn!
    const OrigWorker = window.Worker;
    let startupSpawns = 0;
    window.Worker = class FailingWorker {
        constructor() {
            startupSpawns++;
            setTimeout(() => this.onerror?.({ message: "CSP blocked worker", preventDefault() {} }), 0);
        }
        postMessage() {}
        terminate() {}
    };
    const startFailPool = createWorkerPool(workerMod, { maxWorkers: 1 });
    const startFailErr = await startFailPool.submit(["hash", "z"]).promise.then(() => "unexpected", e => e.message);
    startFailPool.dispose();
    window.Worker = OrigWorker;

    // Clean dispose terminates all workers and rejects post-dispose submits.
    pool.dispose();
    const afterDispose = await pool.submit(["hash", "late"]).promise.then(() => "unexpected", e => e.message);
    return {
        cancelQueued,
        canceledErr,
        cancelActive,
        activeCanceledErr,
        cancelUnknown,
        dActiveErr,
        dQueuedErr,
        startupSpawns,
        startFailErr,
        afterCancelActive: afterCancelActive.trim(),
        r1: r1.trim(),
        r2: r2.trim(),
        r3: r3.trim(),
        statsAfterWork,
        trapErr,
        crashErr,
        afterCrash: afterCrash.trim(),
        statsAfterCrash,
        initErr,
        afterDispose,
        finalStats: pool.stats(),
    };
};

window.runHostEdgeCoverage = async () => {
    // 1) dictionaryBreaks, ellipsize (fit, truncate, impossible width), textBaseline, codec empty cases.
    const breaksB64 = dictionaryBreaks("hello 世界");
    const ellFit = ellipsize(ctx, "hi", 200);
    const ellCut = ellipsize(ctx, "abcdefghij", 35);
    const ellZero = ellipsize(ctx, "abc", 1);
    const baseY = textBaseline(ctx, "14px system-ui", 24);
    const emptyCodec = decodeText("-") === "" && decodeBytes("-").length === 0 && encodeText("") === "-";

    // 2) Platform commands: title, requestClipboardRead (ok + fail), dragleave, ime blur.
    plat.applyCommand("title " + encodeText("kgpui-e2e-title"));
    const clipOk = await plat.requestClipboardRead(async () => "from-host-clip");
    const clipFail = await plat.requestClipboardRead(async () => { throw new Error("denied"); });
    const dt = new DataTransfer();
    canvas.dispatchEvent(new DragEvent("dragenter", { bubbles: true, cancelable: true, dataTransfer: dt, clientX: 10, clientY: 10 }));
    canvas.dispatchEvent(new DragEvent("dragleave", { bubbles: true, cancelable: true, dataTransfer: dt, relatedTarget: null }));
    imeInput.dispatchEvent(new FocusEvent("blur"));

    // 3) Painter edge cases: same-version loadAsset, decode error, unloadAsset, stroke/line/gradient/path/text draw, KGPB validation.
    const tmpCv = document.createElement("canvas");
    tmpCv.width = 64; tmpCv.height = 64;
    const tmpPainter = createPainter(tmpCv, "14px system-ui");
    const sameOk1 = await tmpPainter.loadAsset(1, 5, "./fresh.png");
    const pendV6 = tmpPainter.loadAsset(1, 6, "./fresh.png");
    const sameOk2 = await tmpPainter.loadAsset(1, 5, "./fresh.png");
    await pendV6;
    const badLoad = await tmpPainter.loadAsset(2, 1, "./missing.png");
    const pendUnload = tmpPainter.loadAsset(2, 2, "./fresh.png");
    const unloadedPending = tmpPainter.unloadAsset(2);
    await pendUnload;
    const unloaded = tmpPainter.unloadAsset(1);
    // Animated -> static transitions in both text present() and presentBinary() cancel pending rAF,
    // plus KGPB Stroke (tag 1), unknown tag (99), and unknown draw op ("bogus").
    tmpPainter.present(["0 0 64 64 0 0 32 32 10 20 30 path 2 1 -5 -5 5 5"]);
    tmpPainter.present([
        "0 0 64 64 4 4 40 20 10 20 30 stroke 4 2",
        "0 0 64 64 2 2 20 20 255 0 0 line 2",
        "0 0 64 64 0 0 32 32 10 20 30 gradient 40 50 60 1",
        "0 0 64 64 0 0 32 32 10 20 30 path 2 0 -5 -5 5 5",
        "0 0 64 64 0 0 32 32 10 20 30 text " + encodeText("hi") + " 12 2 1 1 700",
    ]);
    let badOpErr = "";
    try { tmpPainter.present(["0 0 64 64 0 0 32 32 10 20 30 bogus"]); } catch (e) { badOpErr = e.message; }
    // Valid KGPB animated Path (tag 5) followed by valid KGPB Stroke (tag 1) to cover Stroke + rAF cancel.
    const animPathBin = new Uint8Array(12 + 40 + 12 + 16);
    const apv = new DataView(animPathBin.buffer);
    animPathBin.set([0x4b, 0x47, 0x50, 0x42, 1, 0, 0, 0, 1, 0, 0, 0], 0);
    apv.setFloat32(12 + 8, 64, true); apv.setFloat32(12 + 12, 64, true);
    apv.setFloat32(12 + 24, 32, true); apv.setFloat32(12 + 28, 32, true);
    apv.setFloat32(12 + 32, 1, true); animPathBin[12 + 39] = 5;
    apv.setFloat32(52, 2, true); apv.setFloat32(56, 1, true); apv.setUint32(60, 2, true);
    apv.setFloat32(64, -5, true); apv.setFloat32(68, -5, true); apv.setFloat32(72, 5, true); apv.setFloat32(76, 5, true);
    tmpPainter.presentBinary(animPathBin);
    const strokeBin = new Uint8Array(12 + 40 + 8);
    const sv = new DataView(strokeBin.buffer);
    strokeBin.set([0x4b, 0x47, 0x50, 0x42, 1, 0, 0, 0, 1, 0, 0, 0], 0);
    sv.setFloat32(12 + 8, 64, true); sv.setFloat32(12 + 12, 64, true);
    sv.setFloat32(12 + 24, 32, true); sv.setFloat32(12 + 28, 32, true);
    sv.setFloat32(12 + 32, 1, true); strokeBin[12 + 39] = 1;
    sv.setFloat32(52, 4, true); sv.setFloat32(56, 2, true);
    tmpPainter.presentBinary(strokeBin);
    const kgpbErrors = [];
    const badPath = new Uint8Array(12 + 40 + 12);
    badPath.set([0x4b, 0x47, 0x50, 0x42, 1, 0, 0, 0, 1, 0, 0, 0], 0);
    badPath[12 + 39] = 5; // Path tag with pts = 0
    const badTag = new Uint8Array(12 + 40);
    badTag.set([0x4b, 0x47, 0x50, 0x42, 1, 0, 0, 0, 1, 0, 0, 0], 0);
    badTag[12 + 39] = 99;
    for (const bad of [
        new Uint8Array([1, 2, 3]),
        new Uint8Array([0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0]),
        new Uint8Array([0x4b, 0x47, 0x50, 0x42, 2, 0, 0, 0, 0, 0, 0, 0]),
        new Uint8Array([0x4b, 0x47, 0x50, 0x42, 1, 0, 0, 0, 1, 0, 0, 0]),
        badPath,
        badTag,
    ]) {
        try { tmpPainter.presentBinary(bad); } catch (e) { kgpbErrors.push(e.message); }
    }
    tmpPainter.dispose();

    // 3c) WasiExitError (exit 0 & non-zero in command + stream modes) and pre-aborted stream fd_read.
    const savedInstances = window.wasmInstances;
    const wBytes = await (await fetch("./wasm_worker.wasm")).arrayBuffer();
    const wMod = await WebAssembly.compile(wBytes);
    let syncExitErr = "";
    try { run(wMod, ["trap"]); } catch (e) { syncExitErr = e.message; }
    let streamExitErr = "";
    try { await run(wMod, ["trap"], async () => new Uint8Array(), () => {}); } catch (e) { streamExitErr = e.message; }
    const enc = new TextEncoder();
    const mStr = enc.encode("wasi_snapshot_preview1");
    const fStr = enc.encode("proc_exit");
    const exit0Wasm = new Uint8Array([
        0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
        0x01, 0x08, 0x02, 0x60, 0x01, 0x7f, 0x00, 0x60, 0x00, 0x00,
        0x02, 1 + 1 + mStr.length + 1 + fStr.length + 2, 0x01, mStr.length, ...mStr, fStr.length, ...fStr, 0x00, 0x00,
        0x03, 0x02, 0x01, 0x01,
        0x05, 0x03, 0x01, 0x00, 0x01,
        0x07, 0x13, 0x02, 0x06, ...enc.encode("memory"), 0x02, 0x00, 0x06, ...enc.encode("_start"), 0x00, 0x01,
        0x0a, 0x08, 0x01, 0x06, 0x00, 0x41, 0x00, 0x10, 0x00, 0x0b,
    ]);
    const exit0Mod = await WebAssembly.compile(exit0Wasm);
    await run(exit0Mod, [], async () => new Uint8Array(), () => {});
    const preAbort = new AbortController();
    preAbort.abort();
    await run(module, ["stream"], async () => new Uint8Array(), () => {}, { signal: preAbort.signal });
    window.wasmInstances = savedInstances;

    // 3b) bindPlatform.dispose() drops in-flight requestClipboardRead so onEvent never fires post-dispose.
    const lateEvents = [];
    const latePlat = bindPlatform({ canvas: tmpCv, onEvent: ev => lateEvents.push(ev) });
    let resolveClip;
    const lateRead = latePlat.requestClipboardRead(() => new Promise(r => { resolveClip = r; }));
    latePlat.dispose();
    resolveClip("after-dispose");
    await lateRead;

    // 4) bindPointer (mouse down/move/up/cancel, touch down/move/up/cancel, wheel, blur, dispose).
    const ptrCv = document.createElement("canvas");
    ptrCv.width = 100; ptrCv.height = 100;
    const ptrGroup = document.createElement("div");
    ptrGroup.tabIndex = 0;
    document.body.appendChild(ptrGroup);
    ptrGroup.appendChild(ptrCv);
    const ptrLog = [];
    const ptrCtl = bindPointer(ptrCv, ptrGroup, (...a) => ptrLog.push(a[0]));
    ptrCv.setPointerCapture = () => {};
    ptrCv.dispatchEvent(new PointerEvent("pointerdown", { button: 0, pointerId: 1, pointerType: "mouse", isPrimary: true, clientX: 10, clientY: 10 }));
    ptrCv.dispatchEvent(new PointerEvent("pointermove", { pointerId: 1, pointerType: "mouse", isPrimary: true, clientX: 15, clientY: 15 }));
    ptrCv.dispatchEvent(new PointerEvent("pointerup", { button: 0, pointerId: 1, pointerType: "mouse", isPrimary: true, clientX: 15, clientY: 15 }));
    ptrCv.dispatchEvent(new PointerEvent("pointerdown", { button: 0, pointerId: 2, pointerType: "mouse", isPrimary: true, clientX: 10, clientY: 10 }));
    ptrCv.dispatchEvent(new PointerEvent("pointercancel", { pointerId: 2, pointerType: "mouse", isPrimary: true }));
    ptrCv.dispatchEvent(new PointerEvent("pointerdown", { button: 0, pointerId: 3, pointerType: "touch", isPrimary: true, clientX: 20, clientY: 20 }));
    ptrCv.dispatchEvent(new PointerEvent("pointermove", { pointerId: 3, pointerType: "touch", isPrimary: true, clientX: 25, clientY: 25 }));
    ptrCv.dispatchEvent(new PointerEvent("pointerup", { button: 0, pointerId: 3, pointerType: "touch", isPrimary: true, clientX: 25, clientY: 25 }));
    ptrCv.dispatchEvent(new PointerEvent("pointerdown", { button: 0, pointerId: 4, pointerType: "touch", isPrimary: true, clientX: 20, clientY: 20 }));
    ptrCv.dispatchEvent(new PointerEvent("pointercancel", { pointerId: 4, pointerType: "touch", isPrimary: true }));
    ptrCv.dispatchEvent(new WheelEvent("wheel", { deltaY: 10, deltaMode: 1, cancelable: true }));
    ptrGroup.dispatchEvent(new FocusEvent("blur"));
    const ptrCountBeforeDispose = ptrLog.length;
    ptrCtl.dispose();
    ptrCv.dispatchEvent(new PointerEvent("pointerdown", { button: 0, pointerId: 5, pointerType: "mouse", isPrimary: true, clientX: 10, clientY: 10 }));
    const ptrCountAfterDispose = ptrLog.length;
    ptrGroup.remove();

    // 5) mountAccessibility input/range/textarea/attribute-removal & focus restore.
    const axBox = document.createElement("div");
    document.body.appendChild(axBox);
    const axEvents = [];
    const axCtl = mountAccessibility(axBox, msg => axEvents.push(msg));
    axCtl.update('<div id="a1" data-extra="1"><input id="r1" type="range" data-window="1" data-epoch="1" data-node="10" value="2"><textarea id="t1" data-window="1" data-epoch="1" data-node="11" data-focused="true">hello</textarea></div>', true);
    axBox.querySelector("#r1").value = "3";
    axBox.querySelector("#r1").dispatchEvent(new Event("input", { bubbles: true }));
    axBox.querySelector("#t1").value = "world";
    axBox.querySelector("#t1").dispatchEvent(new Event("input", { bubbles: true }));
    // Patch existing unfocused <input> value in place (patchElement INPUT branch).
    axBox.querySelector("#t1").blur();
    axCtl.update('<div id="a1" data-extra="1"><input id="r1" type="range" data-window="1" data-epoch="1" data-node="10" value="5"><textarea id="t1" data-window="1" data-epoch="1" data-node="11">updated</textarea></div>', false);
    // Patch with removed attribute + text node change + child removal.
    axCtl.update('<div id="a1">plain</div>', false);
    axCtl.update('<div id="a1">plain2</div>', false);
    axCtl.dispose();
    axBox.remove();

    return {
        breaksB64Len: breaksB64.length,
        ellFit, ellCut, ellZero,
        baseYFinite: Number.isFinite(baseY),
        emptyCodec,
        title: document.title,
        clipOk, clipFail,
        sameOk1, sameOk2, badLoad, unloaded, unloadedPending, badOpErr, syncExitErr, streamExitErr,
        kgpbErrorsLen: kgpbErrors.length,
        lateEventsLen: lateEvents.length,
        ptrLogLen: ptrLog.length,
        ptrDisposedClean: ptrCountAfterDispose === ptrCountBeforeDispose,
        axEvents,
    };
};

window.disposeHost = async () => {
    abortController.abort();
    plat.dispose();
    painter.dispose();
    binPainter.dispose();
    ax.dispose();
    const afterDispose = await painter.loadAsset(9, 3, "./fresh.png");
    if (useStream && waiter) {
        const resolve = waiter;
        waiter = null;
        resolve(new Uint8Array());
    }
    return { afterDispose, postAbortPaints: window.postAbortPaints, stats: painter.stats() };
};

canvas.addEventListener("pointermove", e => {
    if (e.pointerType === "touch") return;
    const b = canvas.getBoundingClientRect();
    sendEvent("move " + Math.floor(e.clientX - b.left) + " " + Math.floor(e.clientY - b.top));
});
canvas.addEventListener("pointerdown", e => {
    if (e.pointerType === "touch") return;
    const b = canvas.getBoundingClientRect();
    sendEvent("down " + Math.floor(e.clientX - b.left) + " " + Math.floor(e.clientY - b.top));
});
canvas.addEventListener("pointerup", e => {
    if (e.pointerType === "touch") return;
    const b = canvas.getBoundingClientRect();
    sendEvent("up " + Math.floor(e.clientX - b.left) + " " + Math.floor(e.clientY - b.top));
});
canvas.addEventListener("wheel", e => {
    e.preventDefault();
    const b = canvas.getBoundingClientRect();
    sendEvent("wheel " + Math.floor(e.clientX - b.left) + " " + Math.floor(e.clientY - b.top) + " " + Math.round(e.deltaY));
}, { passive: false });
const touchCoords = t => {
    const b = canvas.getBoundingClientRect();
    return [Math.floor(t.clientX - b.left), Math.floor(t.clientY - b.top)];
};
canvas.addEventListener("touchstart", e => {
    for (const t of e.changedTouches) sendEvent("touch begin " + t.identifier + " " + touchCoords(t).join(" "));
});
canvas.addEventListener("touchmove", e => {
    for (const t of e.changedTouches) sendEvent("touch move " + t.identifier + " " + touchCoords(t).join(" "));
});
canvas.addEventListener("touchend", e => {
    for (const t of e.changedTouches) sendEvent("touch end " + t.identifier + " " + touchCoords(t).join(" "));
});
canvas.addEventListener("touchcancel", e => {
    for (const t of e.changedTouches) sendEvent("touch cancel " + t.identifier + " -1 -1");
});
window.addEventListener("keydown", e => {
    if (e.key === "g" || e.key === "G") sendEvent("key 71");
});

if (useStream) {
    run(
        module,
        ["stream"],
        () => queue.length ? Promise.resolve(queue.shift()) : new Promise(r => { waiter = r; }),
        applyOutput,
        { signal: abortController.signal },
    );
} else {
    applyOutput(run(module, []));
}
</script>`;

    const collectCov = process.env.KGPUI_JS_COVERAGE === "1";
    const covMerged = new Map();
    const browser = await chromium.launch({ headless: true });
    try {
        for (const { mode, dpr } of [
            { mode: "stream", dpr: 1 },
            { mode: "command", dpr: 1 },
            { mode: "stream", dpr: 2 },
        ]) {
            const page = await browser.newPage({
                viewport: { width: 400, height: 260 },
                deviceScaleFactor: dpr,
                colorScheme: "light",
                hasTouch: true,
            });
            if (collectCov) await page.coverage.startJSCoverage({ resetOnNavigation: false });
            if (mode === "command") {
                await page.addInitScript(() => { WebAssembly.Suspending = undefined; });
            }
            await page.addInitScript(() => {
                window.wasmInstances = 0;
                WebAssembly.Instance = new Proxy(WebAssembly.Instance, {
                    construct(target, args) {
                        window.wasmInstances++;
                        return Reflect.construct(target, args);
                    },
                });
            });
            const errors = [];
            page.on("pageerror", e => errors.push(e.message));
            await page.route("http://kgpui.wasm/*", async route => {
                const name = path.basename(route.request().url());
                if (name === "index.html") return route.fulfill({ body: pageHtml, contentType: "text/html" });
                if (name === "host.js") return route.fulfill({ body: hostJs, contentType: "text/javascript" });
                if (name === "worker.js") return route.fulfill({ body: workerJs, contentType: "text/javascript" });
                if (name === "wasm_e2e.wasm") return route.fulfill({ body: wasmBytes, contentType: "application/wasm" });
                if (name === "wasm_worker.wasm") return route.fulfill({ body: workerWasmBytes, contentType: "application/wasm" });
                if (name === "fresh.png") return route.fulfill({ body: GREEN_PNG, contentType: "image/png" });
                if (name === "stale.png") {
                    await new Promise(r => setTimeout(r, 60));
                    return route.fulfill({ body: RED_PNG, contentType: "image/png" });
                }
                return route.abort();
            });

            await page.goto("http://kgpui.wasm/index.html");
            await page.waitForSelector("canvas[data-state]", { timeout: 5000 });
            const canvas = page.locator("#cv");
            assert.equal(await canvas.getAttribute("data-runtime"), mode);

            // Check runMeasured + async loadAsset race + strict monotonic downgrade rejection + HiDPI backing store!
            const measured = await page.evaluate(() => window.measuredOut);
            assert.match(measured, /^MEASURED [1-9][0-9]*$/);
            assert.deepEqual(await page.evaluate(() => window.assetRace), { freshOk: true, staleOk: false, downgradeOk: false });
            const backing = await canvas.evaluate(c => [c.width, c.height]);
            assert.deepEqual(backing, [400 * dpr, 260 * dpr]);

            const state = async () => (await canvas.getAttribute("data-state")).split(" ").map(Number);
            const platState = async () => (await canvas.getAttribute("data-plat")).split(" ").map(Number);
            const waitFrames = async prev => page.waitForFunction(
                n => Number(document.querySelector("#cv").dataset.frames) > n,
                prev,
                { timeout: 3000 },
            );
            const pixel = (x, y) => canvas.evaluate((c, [px, py, scale]) => {
                const d = c.getContext("2d").getImageData(Math.floor(px * scale), Math.floor(py * scale), 1, 1).data;
                return [d[0], d[1], d[2]];
            }, [x, y, dpr]);

            // Initial Canvas pixel checks (work at both 1x and HiDPI 2x!):
            assert.deepEqual(await pixel(150, 40), [30, 41, 59]);     // deferred popup escaping clip
            assert.deepEqual(await pixel(60, 25), [226, 232, 240]);   // invisible ghost preserves surface
            assert.deepEqual(await pixel(280, 212), [255, 0, 255]);   // inline RGBA image texture
            // Inline RGBA image (1) + shadow_sm() box-shadow rasterized tiles (>=1)
            assert.ok(Number(await canvas.getAttribute("data-textures")) >= 2);
            assert.deepEqual(await pixel(312, 212), [0, 255, 0]);     // fresh asset v2 (never stale red)
            assert.deepEqual(await pixel(280, 172), [0, 200, 83]);    // ellipse

            // Animated Path + prefers-reduced-motion freeze!
            const spinnerSnap = () => canvas.evaluate((c, s) =>
                Array.from(c.getContext("2d").getImageData(340 * s, 152 * s, 40 * s, 40 * s).data), dpr);
            const s0 = await spinnerSnap();
            await page.waitForFunction(([before, s]) => {
                const d = document.querySelector("#cv").getContext("2d").getImageData(340 * s, 152 * s, 40 * s, 40 * s).data;
                return d.some((v, i) => v !== before[i]);
            }, [s0, dpr], { timeout: 2500 });
            // Freeze animated path under prefers-reduced-motion, then assert pixel-for-pixel parity
            // between text present() and KGPB binary presentBinary()!
            await page.emulateMedia({ reducedMotion: "reduce" });
            await page.evaluate(() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))));
            const frozen = await spinnerSnap();
            await page.evaluate(() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))));
            assert.deepEqual(await spinnerSnap(), frozen);
            const binEq = await page.evaluate(() => window.compareBinaryPixels());
            assert.equal(binEq.equal, true, `KGPB binary vs text pixel mismatch: ${JSON.stringify(binEq)}`);
            assert.ok(binEq.bytes > 0);

            // Capture DOM node reference for incremental ARIA reconciler identity check!
            await page.evaluate(() => { window.themeBtnNode = document.getElementById("kgpui-9-15"); });

            // CDP Accessibility tree inspection!
            const cdp = await page.context().newCDPSession(page);
            await cdp.send("Accessibility.enable");
            const { nodes: axNodes } = await cdp.send("Accessibility.getFullAXTree");
            assert.ok(axNodes.some(n => n.role?.value === "button" && n.name?.value === "Dark Theme"));

            // Dismiss deferred popup via outside click -> reveals editor (#334155)!
            let f = Number(await canvas.getAttribute("data-frames"));
            await page.mouse.click(300, 100);
            await waitFrames(f);
            assert.deepEqual(await pixel(150, 40), [51, 65, 85]);
            assert.equal((await state())[3], 1);

            // CSS Cursor sync + Named group_hover("row")!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.mouse.move(60, 70); // theme_btn -> pointer
            await waitFrames(f);
            assert.equal(await canvas.evaluate(c => c.style.cursor), "pointer");

            f = Number(await canvas.getAttribute("data-frames"));
            await page.mouse.move(20, 25); // card -> grab + group_hover accent
            await waitFrames(f);
            assert.equal(await canvas.evaluate(c => c.style.cursor), "grab");
            assert.deepEqual(await pixel(10, 25), [37, 99, 235]);

            // In-app Drag & Drop card (20,25) -> folder (320,60) -> folder turns amber #f59e0b!
            await page.mouse.down();
            await page.mouse.move(180, 42);
            await page.mouse.move(320, 60);
            f = Number(await canvas.getAttribute("data-frames"));
            await page.mouse.up();
            await waitFrames(f);
            assert.equal((await state())[2], 901);
            assert.deepEqual(await pixel(320, 60), [245, 158, 11]);

            // Focus editor (180, 60) -> cursor text + multi-stroke chord "g g" -> green #16a34a!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.mouse.click(180, 60);
            await waitFrames(f);
            assert.equal(await canvas.evaluate(c => c.style.cursor), "text");
            await page.keyboard.press("g");
            f = Number(await canvas.getAttribute("data-frames"));
            await page.keyboard.press("g");
            await waitFrames(f);
            assert.equal((await state())[1], 1);
            assert.deepEqual(await pixel(180, 60), [22, 163, 74]);

            // Real IME composition events on #ime proxy + ime_rect positioning + blur cancel!
            const imeBox = await page.locator("#ime").evaluate(el => ({
                left: el.style.left, top: el.style.top,
            }));
            assert.deepEqual(imeBox, { left: "132px", top: "24px" });
            f = Number(await canvas.getAttribute("data-frames"));
            await page.evaluate(() => {
                const el = document.getElementById("ime");
                el.dispatchEvent(new CompositionEvent("compositionstart", { data: "" }));
                el.dispatchEvent(new CompositionEvent("compositionupdate", { data: "zhong" }));
            });
            await waitFrames(f);
            assert.equal((await platState())[9], 1); // editor.composing == 1
            f = Number(await canvas.getAttribute("data-frames"));
            await page.evaluate(() => {
                const el = document.getElementById("ime");
                el.dispatchEvent(new CompositionEvent("compositionend", { data: "中文" }));
            });
            await waitFrames(f);
            assert.equal((await platState())[9], 0);
            assert.equal(await canvas.getAttribute("data-text"), "中文");

            // Monotonic Clipboard write + stale-sequence rejection!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.evaluate(() => window.sendEvent("clip_write aGVsbG8td2FzbQ=="));
            await waitFrames(f);
            assert.equal(await canvas.getAttribute("data-clip"), "hello-wasm");
            assert.deepEqual(await page.evaluate(() => window.emittedClipboard), ["hello-wasm"]);
            f = Number(await canvas.getAttribute("data-frames"));
            await page.evaluate(() => window.sendEvent("clip_read 1 c3RhbGU="));
            await waitFrames(f);
            assert.equal((await platState())[5], 1); // clip_stale == 1
            assert.equal(await canvas.getAttribute("data-clip"), "hello-wasm");

            // Real Browser OS File Drop (DataTransfer with UTF-8 filenames)!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.evaluate(() => {
                const c = document.getElementById("cv");
                const dt = new DataTransfer();
                dt.items.add(new File(["a"], "report.pdf", { type: "application/pdf" }));
                dt.items.add(new File(["b"], "设计稿.png", { type: "image/png" }));
                c.dispatchEvent(new DragEvent("dragenter", { clientX: 320, clientY: 60, dataTransfer: dt, bubbles: true, cancelable: true }));
                c.dispatchEvent(new DragEvent("dragover", { clientX: 320, clientY: 60, dataTransfer: dt, bubbles: true, cancelable: true }));
                c.dispatchEvent(new DragEvent("drop", { clientX: 320, clientY: 60, dataTransfer: dt, bubbles: true, cancelable: true }));
            });
            await waitFrames(f);
            assert.equal((await platState())[3], 2); // files_dropped == 2

            // Real Wheel scroll (Playwright mouse.wheel delta scales by deviceScaleFactor in Chromium)!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.mouse.move(180, 60);
            await page.mouse.wheel(0, 40 * dpr);
            await waitFrames(f);
            assert.equal((await platState())[2], 40);

            // Real Multi-Touch 2-finger pinch (2x scale) + 90-degree rotate + touchCancel via CDP!
            const multi = (type, ...pts) => cdp.send("Input.dispatchTouchEvent", {
                type,
                touchPoints: pts.map(([x, y], i) => ({ x, y, id: 42 + i })),
            });
            await multi("touchStart", [80, 40], [120, 40]);
            f = Number(await canvas.getAttribute("data-frames"));
            await multi("touchMove", [80, 40], [160, 40]);
            await waitFrames(f);
            assert.equal((await platState())[7], 200); // pinch 2.00x
            f = Number(await canvas.getAttribute("data-frames"));
            await multi("touchMove", [80, 40], [80, 120]);
            await waitFrames(f);
            assert.equal((await platState())[8], 90);  // rotation 90 deg
            f = Number(await canvas.getAttribute("data-frames"));
            await multi("touchCancel");
            await waitFrames(f);
            assert.equal((await platState())[6], 0);   // touch_count == 0

            // Click InteractiveText "docs" (175, 150) — natural width [162..195.6); (210, 150) is outside!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.mouse.click(210, 150);
            await waitFrames(f);
            assert.equal((await state())[4], 0);
            f = Number(await canvas.getAttribute("data-frames"));
            await page.mouse.click(175, 150);
            await waitFrames(f);
            assert.equal((await state())[4], 1);

            // Verify incremental DOM patcher preserved the exact <button> DOM node across all frames!
            const domPreserved = await page.evaluate(() => window.themeBtnNode && window.themeBtnNode === document.getElementById("kgpui-9-15"));
            assert.equal(domPreserved, true, "mountAccessibility destroyed/recreated unchanged button DOM node");

            // Stale-epoch DOM action rejected, then real ARIA DOM button flips theme to Dark!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.evaluate(() => window.sendEvent("dom 9 1 15 press"));
            await waitFrames(f);
            assert.equal((await state())[5], 1);
            assert.equal((await state())[0], 0);
            f = Number(await canvas.getAttribute("data-frames"));
            await page.getByRole("button", { name: "Dark Theme" }).evaluate(b => b.click());
            await waitFrames(f);
            assert.equal((await state())[0], 1);
            assert.deepEqual(await pixel(60, 200), [30, 41, 59]);
            assert.equal(await page.getByRole("button", { name: "Light Theme" }).count(), 1);

            // prefers-color-scheme: dark -> light transitions via bindPlatform matchMedia!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.emulateMedia({ colorScheme: "dark" });
            await waitFrames(f);
            assert.equal((await state())[0], 1);
            f = Number(await canvas.getAttribute("data-frames"));
            await page.emulateMedia({ colorScheme: "light" });
            await waitFrames(f);
            assert.equal((await state())[0], 0);

            // Live Viewport Resize via ResizeObserver!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.setViewportSize({ width: 480, height: 300 });
            await waitFrames(f);
            const resized = await platState();
            assert.deepEqual(resized.slice(0, 2), [480 * dpr, 300 * dpr]);

            // Inline RGBA Texture GC check!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.evaluate(() => window.sendEvent("hideimg"));
            await waitFrames(f);
            assert.equal(await canvas.getAttribute("data-textures"), "0");

            // Transparent root repaint check: clearRect must leave exact [0,0,0,0] where old opaque UI was!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.evaluate(() => window.sendEvent("transparent"));
            await waitFrames(f);
            const clearedRgba = await canvas.evaluate((c, s) =>
                Array.from(c.getContext("2d").getImageData(Math.floor(200 * s), Math.floor(150 * s), 1, 1).data), dpr);
            assert.deepEqual(clearedRgba, [0, 0, 0, 0], "Canvas failed to clear previous frame on transparent repaint");

            // Verify real Web Worker Pool (parallel, queued & active hard cancel, trap, real worker.onerror recovery, init_error, dispose)!
            if (mode === "stream" && dpr === 1) {
                const wr = await page.evaluate(() => window.runWorkerPoolTest());
                assert.equal(wr.cancelQueued, true);
                assert.equal(wr.canceledErr, "Job canceled");
                assert.equal(wr.cancelActive, true);
                assert.equal(wr.activeCanceledErr, "Job canceled");
                assert.match(wr.afterCancelActive, /^OK 11 [0-9]+$/);
                assert.match(wr.r1, /^OK 13 [0-9]+$/);
                assert.match(wr.r2, /^SPIN alpha [0-9]+$/);
                assert.match(wr.r3, /^SPIN beta [0-9]+$/);
                assert.ok(wr.statsAfterWork.workers <= 2 && wr.statsAfterWork.busy === 0 && wr.statsAfterWork.queued === 0);
                assert.ok(wr.trapErr.includes("intentional worker trap"), `Unexpected trap err: ${wr.trapErr}`);
                assert.ok(wr.crashErr.includes("Simulated uncaught worker crash"), `Unexpected crash err: ${wr.crashErr}`);
                assert.match(wr.afterCrash, /^OK 9 [0-9]+$/);
                assert.ok(wr.statsAfterCrash.crashRecoveries >= 1, "worker.onerror crash recovery was not exercised");
                assert.ok(wr.initErr.length > 0 && wr.initErr !== "unexpected", `Unexpected init_error: ${wr.initErr}`);
                assert.equal(wr.cancelUnknown, false);
                assert.equal(wr.dActiveErr, "WorkerPool disposed");
                assert.equal(wr.dQueuedErr, "WorkerPool disposed");
                assert.equal(wr.startupSpawns, 1);
                assert.equal(wr.startFailErr, "CSP blocked worker");
                assert.equal(wr.afterDispose, "WorkerPool disposed");
                assert.deepEqual(wr.finalStats, { workers: 0, busy: 0, queued: 0, crashRecoveries: wr.statsAfterCrash.crashRecoveries, disposed: true });
                console.log("Chromium Web Worker pool (parallel, hard active cancel, trap, real onerror recovery, init_error, dispose) passed");

                await page.emulateMedia({ reducedMotion: "no-preference" });
                const edge = await page.evaluate(() => window.runHostEdgeCoverage());
                assert.ok(edge.breaksB64Len > 0 && edge.ellFit === "hi" && edge.ellCut.endsWith("…") && edge.ellZero === "");
                assert.ok(edge.baseYFinite && edge.emptyCodec && edge.title === "kgpui-e2e-title");
                assert.ok(edge.clipOk && !edge.clipFail && edge.sameOk1 && edge.sameOk2 && !edge.badLoad && edge.unloaded);
                assert.ok(edge.badOpErr.includes("Unknown paint operation") && edge.syncExitErr.includes("WASI exit") && edge.streamExitErr.includes("WASI exit"));
                assert.equal(edge.kgpbErrorsLen, 6);
                assert.equal(edge.lateEventsLen, 0);
                assert.ok(edge.ptrLogLen >= 10 && edge.ptrDisposedClean);
                assert.ok(edge.axEvents.some(e => e.includes("10 number 3")) && edge.axEvents.some(e => e.includes("11 value ")));
            }

            // Single persistent WASM instance check in stream mode (1 for runMeasured + 1 for stream = 2 total)!
            const instanceCount = await page.evaluate(() => window.wasmInstances);
            if (mode === "stream") {
                assert.equal(instanceCount, 2, `Stream mode expected 2 instances (1 measure + 1 stream), got ${instanceCount}`);
            } else {
                assert.ok(instanceCount >= 15, `Command mode expected >=15 instances, got ${instanceCount}`);
            }

            // Clean dispose + AbortSignal suppression!
            const disposed = await page.evaluate(() => window.disposeHost());
            assert.equal(disposed.afterDispose, false);
            assert.equal(disposed.postAbortPaints, 0);
            assert.deepEqual(disposed.stats, { textures: 0, assets: 0, pending: 0, disposed: true });

            assert.deepEqual(errors, [], `Uncaught browser errors in ${mode}@${dpr}x: ${errors.join("; ")}`);
            console.log(`Chromium full Enterprise WASM E2E (${mode}@${dpr}x, instances=${instanceCount}) passed`);
            if (collectCov) {
                const entries = await page.coverage.stopJSCoverage();
                for (const entry of entries) {
                    if (!entry.url.endsWith("/host.js") && !entry.url.endsWith("/worker.js")) continue;
                    const key = path.basename(entry.url);
                    let rec = covMerged.get(key);
                    if (!rec) {
                        rec = { source: entry.source, hit: new Uint8Array(entry.source.length) };
                        covMerged.set(key, rec);
                    }
                    const allRanges = [];
                    for (const fn of entry.functions) {
                        for (const r of fn.ranges) allRanges.push(r);
                    }
                    allRanges.sort((a, b) => (b.endOffset - b.startOffset) - (a.endOffset - a.startOffset));
                    const pageHit = new Uint8Array(rec.hit.length);
                    for (const r of allRanges) {
                        const s = Math.max(0, r.startOffset);
                        const e = Math.min(rec.hit.length, r.endOffset);
                        if (e > s) pageHit.fill(r.count > 0 ? 1 : 0, s, e);
                    }
                    for (let p = 0; p < pageHit.length; p++) {
                        if (pageHit[p]) rec.hit[p] = 1;
                    }
                }
            }
            await page.close();
        }
        if (collectCov) {
            let totHit = 0, totLines = 0;
            for (const [key, { source, hit }] of covMerged.entries()) {
                const lines = source.split("\n");
                let pos = 0, covered = 0, total = 0;
                const missed = [];
                for (let i = 0; i < lines.length; i++) {
                    const text = lines[i];
                    const trimmed = text.trim();
                    const end = pos + text.length;
                    if (trimmed && !trimmed.startsWith("//") && !trimmed.startsWith("/*") && !trimmed.startsWith("*") && trimmed !== "{" && trimmed !== "}" && trimmed !== "};" && trimmed !== ");" && trimmed !== "break;") {
                        total++;
                        let any = false;
                        for (let p = pos; p < end; p++) { if (hit[p]) { any = true; break; } }
                        if (any) covered++; else missed.push(i + 1);
                    }
                    pos = end + 1;
                }
                totHit += covered; totLines += total;
                console.log(`JS_COV ${key}: ${covered}/${total} (${(100 * covered / total).toFixed(2)}%) missed=[${missed.slice(0, 30).join(",")}${missed.length > 30 ? ",..." : ""}]`);
            }
            console.log(`JS_COV TOTAL: ${totHit}/${totLines} (${(100 * totHit / totLines).toFixed(2)}%)`);
        }
    } finally {
        await browser.close();
    }
}

(async () => {
    verifyNativeWasmTraceParity();
    await verifyChromiumHost();
})().catch(err => {
    console.error(err);
    process.exitCode = 1;
});

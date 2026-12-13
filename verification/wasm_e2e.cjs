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
    "down 210 150",
    "up 210 150",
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
import { run, runMeasured, createPainter, mountAccessibility, bindPlatform, decodeText } from "./host.js";
import { createWorkerPool } from "./worker.js";

const canvas = document.getElementById("cv");
const imeInput = document.getElementById("ime");
const axRoot = document.getElementById("ax");
const painter = createPainter(canvas, "500 14px system-ui");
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

// Verify async loadAsset race: slow stale v1 vs fast fresh v2.
const stalePromise = painter.loadAsset(9, 1, "./stale.png");
const freshPromise = painter.loadAsset(9, 2, "./fresh.png");
const [freshOk, staleOk] = await Promise.all([freshPromise, stalePromise]);
window.assetRace = { freshOk, staleOk };

const encoder = new TextEncoder();
const history = [];
const queue = [];
let waiter = null;
let frameCount = 0;
window.emittedClipboard = [];
let currentFocus = 0;

const plat = bindPlatform({
    canvas,
    imeInput,
    onEvent: line => sendEvent(line),
    onClipboard: text => window.emittedClipboard.push(text),
    getImeField: () => currentFocus || 11,
});

function applyOutput(text) {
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
        } else if (plat.applyCommand(l)) {
            continue;
        } else {
            commands.push(l);
        }
    }
    painter.present(commands);
    frameCount++;
    canvas.dataset.frames = String(frameCount);
    canvas.dataset.textures = String(painter.stats().textures);
}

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

    // Crash/trap isolation: faulting job rejects, next job still succeeds!
    const crashJob = pool.submit(["trap"]);
    const crashErr = await crashJob.promise.then(() => "unexpected", e => e.message);
    const afterCrash = await pool.submit(["hash", "recovered"]).promise;

    // Clean dispose terminates all workers and rejects post-dispose submits.
    pool.dispose();
    const afterDispose = await pool.submit(["hash", "late"]).promise.then(() => "unexpected", e => e.message);
    return {
        cancelQueued,
        canceledErr,
        r1: r1.trim(),
        r2: r2.trim(),
        r3: r3.trim(),
        statsAfterWork,
        crashErr,
        afterCrash: afterCrash.trim(),
        afterDispose,
        finalStats: pool.stats(),
    };
};

window.disposeHost = async () => {
    plat.dispose();
    painter.dispose();
    ax.dispose();
    const afterDispose = await painter.loadAsset(9, 3, "./fresh.png");
    if (useStream && waiter) {
        const resolve = waiter;
        waiter = null;
        resolve(new Uint8Array());
    }
    return { afterDispose, stats: painter.stats() };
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
    );
} else {
    applyOutput(run(module, []));
}
</script>`;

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

            // Check runMeasured + async loadAsset race + HiDPI backing store!
            const measured = await page.evaluate(() => window.measuredOut);
            assert.match(measured, /^MEASURED [1-9][0-9]*$/);
            assert.deepEqual(await page.evaluate(() => window.assetRace), { freshOk: true, staleOk: false });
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
            await page.emulateMedia({ reducedMotion: "reduce" });
            await page.evaluate(() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))));
            const frozen = await spinnerSnap();
            await page.evaluate(() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))));
            assert.deepEqual(await spinnerSnap(), frozen);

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

            // Click InteractiveText "docs" (210, 150)!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.mouse.click(210, 150);
            await waitFrames(f);
            assert.equal((await state())[4], 1);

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

            // Verify real Web Worker Pool running compiled wasm_worker.wasm inside Chromium Workers!
            if (mode === "stream" && dpr === 1) {
                const wr = await page.evaluate(() => window.runWorkerPoolTest());
                assert.equal(wr.cancelQueued, true);
                assert.equal(wr.canceledErr, "Job canceled");
                assert.match(wr.r1, /^OK 13 [0-9]+$/);
                assert.match(wr.r2, /^SPIN alpha [0-9]+$/);
                assert.match(wr.r3, /^SPIN beta [0-9]+$/);
                assert.ok(wr.statsAfterWork.workers <= 2 && wr.statsAfterWork.busy === 0 && wr.statsAfterWork.queued === 0);
                assert.ok(wr.crashErr.includes("intentional worker trap"), `Unexpected crash err: ${wr.crashErr}`);
                assert.match(wr.afterCrash, /^OK 9 [0-9]+$/);
                assert.equal(wr.afterDispose, "WorkerPool disposed");
                assert.deepEqual(wr.finalStats, { workers: 0, busy: 0, queued: 0, disposed: true });
                console.log("Chromium Web Worker pool (parallel WASM jobs, cancel, crash recovery, dispose) passed");
            }

            // Single persistent WASM instance check in stream mode (1 for runMeasured + 1 for stream = 2 total)!
            const instanceCount = await page.evaluate(() => window.wasmInstances);
            if (mode === "stream") {
                assert.equal(instanceCount, 2, `Stream mode expected 2 instances (1 measure + 1 stream), got ${instanceCount}`);
            } else {
                assert.ok(instanceCount >= 15, `Command mode expected >=15 instances, got ${instanceCount}`);
            }

            // Clean dispose!
            const disposed = await page.evaluate(() => window.disposeHost());
            assert.equal(disposed.afterDispose, false);
            assert.deepEqual(disposed.stats, { textures: 0, assets: 0, pending: 0, disposed: true });

            assert.deepEqual(errors, [], `Uncaught browser errors in ${mode}@${dpr}x: ${errors.join("; ")}`);
            console.log(`Chromium full Enterprise WASM E2E (${mode}@${dpr}x, instances=${instanceCount}) passed`);
            await page.close();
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

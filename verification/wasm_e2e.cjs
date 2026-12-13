// Full WASM + Chromium E2E test driver for kgpui.
// Verifies:
// 1. Native vs wasm32-wasip1 byte-for-byte parity across core & browser suites
// 2. Real Chromium Canvas 2D pixel readback + ARIA DOM + CDP Accessibility tree
//    in BOTH JSPI stream mode (single persistent WASM instance) and command mode
// 3. Deferred overlays, group_hover, invisible, Drag & Drop, key_context chords,
//    InteractiveText, GlobalCell theme toggle, animated Path + prefers-reduced-motion,
//    inline RGBA texture GC, async Asset load race rejection, stale-epoch DOM rejection,
//    and clean dispose().
const assert = require("node:assert/strict");
const { execFileSync } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");
const { WASI } = require("node:wasi");

const [targetDir, rootDir] = process.argv.slice(2);
assert.ok(targetDir && rootDir, "usage: node verification/wasm_e2e.cjs <targetDir> <rootDir>");

function runWasi(wasmPath, args = []) {
    const out = execFileSync(process.execPath, [
        "-e",
        `const {WASI}=require("node:wasi"),fs=require("node:fs");` +
        `const a=JSON.parse(process.argv[1]);` +
        `const w=new WASI({version:"preview1",args:a});` +
        `const m=new WebAssembly.Module(fs.readFileSync(a[0]));` +
        `process.exitCode=w.start(new WebAssembly.Instance(m,{wasi_snapshot_preview1:w.wasiImport}));`,
        JSON.stringify([wasmPath, ...args]),
    ], { encoding: "utf8" });
    return out;
}

// 1x1 solid green PNG (RGB 0, 255, 0) for async asset loading + race test.
const GREEN_PNG = Buffer.from(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNg+M8AAAICAQB7V4+fAAAAAElFTkSuQmCC",
    "base64",
);
// 1x1 solid red PNG (RGB 255, 0, 0) for stale asset race check (must never appear!).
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
    "down 210 150",
    "up 210 150",
    "dom 9 1 15 press",
    "dom 9 14 15 press",
    "hideimg",
];

function verifyWasiCoreSuites() {
    // Core enterprise & M0-M5 subsystems compiled directly to wasm32-wasip1.
    for (const suite of [
        "enterprise_e2e",
        "overlay",
        "element_actions",
        "drag_drop",
        "styled_parity",
        "globals_appearance",
        "styled_text",
    ]) {
        const wasmPath = path.join(targetDir, `${suite}.wasm`);
        runWasi(wasmPath);
    }

    // Browser protocol snapshot tests: assert exact byte-for-byte parity with golden files.
    for (const snap of ["opacity_browser", "text_style_browser", "label_flow_browser"]) {
        const actual = runWasi(path.join(targetDir, `${snap}.wasm`));
        const expected = fs.readFileSync(path.join(rootDir, "tests", `${snap}.txt`), "utf8");
        assert.equal(actual, expected, `WASM snapshot mismatch for ${snap}`);
    }
    const flexOut = runWasi(path.join(targetDir, "flex_box_browser.wasm"));
    assert.ok(flexOut.includes("48.0 41.0 90.0 42.0 48.0 41.0 90.0 42.0 34 68 102 fill "));

    // Native vs WASM full interactive trace byte-for-byte parity!
    const nativeOut = execFileSync(path.join(targetDir, "wasm_e2e_native"), TRACE_EVENTS, { encoding: "utf8" });
    const wasmOut = runWasi(path.join(targetDir, "wasm_e2e.wasm"), TRACE_EVENTS);
    assert.equal(wasmOut, nativeOut, "wasm_e2e.wasm output diverged from native binary");
    assert.ok(wasmOut.startsWith("STATE 1 1 901 1 1 1 15 16\n"), `Unexpected final state: ${wasmOut.split("\n")[0]}`);
    console.log("WASI core suites (7 enterprise/GPUI + 4 browser snapshots + native/WASM trace parity) passed");
}

async function verifyChromiumHost() {
    const { chromium } = require("playwright");
    const hostJs = fs.readFileSync(path.join(rootDir, "infrastructure", "browser", "host.js"));
    const wasmBytes = fs.readFileSync(path.join(targetDir, "wasm_e2e.wasm"));

    const pageHtml = `<!doctype html>
<meta charset="utf-8">
<style>
  html, body { margin: 0; padding: 0; overflow: hidden; background: #000; }
  #stage { position: relative; width: 400px; height: 260px; }
  canvas { display: block; width: 400px; height: 260px; }
  #ax { position: absolute; inset: 0; pointer-events: none; opacity: 0.01; }
  #ax button { pointer-events: auto; }
</style>
<div id="stage">
  <canvas id="cv" width="400" height="260" tabindex="0"></canvas>
  <div id="ax"></div>
</div>
<script type="module">
import { run, createPainter, mountAccessibility, decodeText } from "./host.js";

const canvas = document.getElementById("cv");
const axRoot = document.getElementById("ax");
const painter = createPainter(canvas, "500 14px system-ui");
const module = await WebAssembly.compileStreaming(fetch("./wasm_e2e.wasm"));
const useStream = typeof WebAssembly.Suspending === "function" && typeof WebAssembly.promising === "function";
canvas.dataset.runtime = useStream ? "stream" : "command";

// Exercise async loadAsset race: start stale v1 (slow) and newer v2 (fast).
const stalePromise = painter.loadAsset(9, 1, "./stale.png");
const freshPromise = painter.loadAsset(9, 2, "./fresh.png");
const [freshOk, staleOk] = await Promise.all([freshPromise, stalePromise]);
window.assetRace = { freshOk, staleOk };

const encoder = new TextEncoder();
const history = [];
const queue = [];
let waiter = null;
let frameCount = 0;

function applyOutput(text) {
    const lines = text.trimEnd().split("\\n");
    const stateLine = lines.find(l => l.startsWith("STATE "));
    const ariaLine = lines.find(l => l.startsWith("ARIA "));
    const commands = lines.filter(l => l && !l.startsWith("STATE ") && !l.startsWith("ARIA ") && l !== "END");
    if (stateLine) canvas.dataset.state = stateLine.slice(6);
    if (ariaLine) ax.update(decodeText(ariaLine.slice(5)));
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
window.disposeHost = async () => {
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
    const b = canvas.getBoundingClientRect();
    sendEvent("move " + Math.floor(e.clientX - b.left) + " " + Math.floor(e.clientY - b.top));
});
canvas.addEventListener("pointerdown", e => {
    const b = canvas.getBoundingClientRect();
    sendEvent("down " + Math.floor(e.clientX - b.left) + " " + Math.floor(e.clientY - b.top));
});
canvas.addEventListener("pointerup", e => {
    const b = canvas.getBoundingClientRect();
    sendEvent("up " + Math.floor(e.clientX - b.left) + " " + Math.floor(e.clientY - b.top));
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
        for (const mode of ["stream", "command"]) {
            const page = await browser.newPage({ viewport: { width: 400, height: 260 }, deviceScaleFactor: 1 });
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
                if (name === "wasm_e2e.wasm") return route.fulfill({ body: wasmBytes, contentType: "application/wasm" });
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

            // Verify async asset race rejected stale v1 and kept fresh v2 (cyan, never red).
            const race = await page.evaluate(() => window.assetRace);
            assert.deepEqual(race, { freshOk: true, staleOk: false });

            const state = async () => (await canvas.getAttribute("data-state")).split(" ").map(Number);
            const waitFrames = async prev => page.waitForFunction(
                n => Number(document.querySelector("#cv").dataset.frames) > n,
                prev,
                { timeout: 3000 },
            );
            const pixel = (x, y) => canvas.evaluate((c, [px, py]) => {
                const d = c.getContext("2d").getImageData(px, py, 1, 1).data;
                return [d[0], d[1], d[2]];
            }, [x, y]);

            // Initial frame checks:
            // - Deferred popup escapes sidebar clip (x=120) and paints #1e293b (30,41,59) at (150, 40)
            assert.deepEqual(await pixel(150, 40), [30, 41, 59]);
            // - Invisible ghost at (60, 25) does NOT paint red; shows sidebar surface #e2e8f0 (226,232,240)
            assert.deepEqual(await pixel(60, 25), [226, 232, 240]);
            // - Inline RGBA image texture (magenta 255,0,255) rendered at (280, 212) and cached (textures=1)
            assert.deepEqual(await pixel(280, 212), [255, 0, 255]);
            assert.equal(await canvas.getAttribute("data-textures"), "1");
            // - Async fresh asset v2 (green 0,255,0) rendered at (312, 212), never stale red (255,0,0)
            assert.deepEqual(await pixel(312, 212), [0, 255, 0]);
            // - Ellipse green (0,200,83) at (280, 172)
            assert.deepEqual(await pixel(280, 172), [0, 200, 83]);

            // Animated spinner path check + prefers-reduced-motion freeze!
            const spinnerSnap = () => canvas.evaluate(c => Array.from(c.getContext("2d").getImageData(340, 152, 40, 40).data));
            const s0 = await spinnerSnap();
            await page.waitForFunction(before => {
                const d = document.querySelector("#cv").getContext("2d").getImageData(340, 152, 40, 40).data;
                return d.some((v, i) => v !== before[i]);
            }, s0, { timeout: 2500 });
            await page.emulateMedia({ reducedMotion: "reduce" });
            await page.evaluate(() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))));
            const frozen = await spinnerSnap();
            await page.evaluate(() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))));
            assert.deepEqual(await spinnerSnap(), frozen, "Animated path did not freeze under prefers-reduced-motion");

            // CDP Accessibility tree inspection!
            const cdp = await page.context().newCDPSession(page);
            await cdp.send("Accessibility.enable");
            const { nodes: axNodes } = await cdp.send("Accessibility.getFullAXTree");
            assert.ok(axNodes.some(n => n.role?.value === "button" && n.name?.value === "Dark Theme"));

            // Step 1: Click outside deferred popup (300, 100) -> dismisses popup, reveals editor (#334155 = 51,65,85)!
            let f = Number(await canvas.getAttribute("data-frames"));
            await page.mouse.click(300, 100);
            await waitFrames(f);
            assert.deepEqual(await pixel(150, 40), [51, 65, 85]);
            assert.equal((await state())[3], 1); // outside_closed == 1

            // Step 2: Hover group("row") card at (20, 25) -> badge turns accent #2563eb (37,99,235)!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.mouse.move(20, 25);
            await waitFrames(f);
            assert.deepEqual(await pixel(10, 25), [37, 99, 235]);

            // Step 3: In-app Drag & Drop card (20,25) -> folder (320,60) -> folder turns amber #f59e0b (245,158,11)!
            await page.mouse.down();
            await page.mouse.move(180, 42);
            await page.mouse.move(320, 60);
            f = Number(await canvas.getAttribute("data-frames"));
            await page.mouse.up();
            await waitFrames(f);
            assert.equal((await state())[2], 901);
            assert.deepEqual(await pixel(320, 60), [245, 158, 11]);

            // Step 4: Focus editor (180, 60) + multi-stroke chord "g g" -> editor turns green #16a34a (22,163,74)!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.mouse.click(180, 60);
            await waitFrames(f);
            await page.keyboard.press("g");
            f = Number(await canvas.getAttribute("data-frames"));
            await page.keyboard.press("g");
            await waitFrames(f);
            assert.equal((await state())[1], 1);
            assert.deepEqual(await pixel(180, 60), [22, 163, 74]);

            // Step 5: Click InteractiveText link "docs" inside rich cell (210, 150)!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.mouse.click(210, 150);
            await waitFrames(f);
            assert.equal((await state())[4], 1);

            // Step 6: Stale-epoch DOM action rejected, then real ARIA DOM button click flips GlobalCell<WebTheme> to Dark!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.evaluate(() => window.sendEvent("dom 9 1 15 press"));
            await waitFrames(f);
            assert.equal((await state())[5], 1); // stale_rejected == 1
            assert.equal((await state())[0], 0); // still Light theme

            f = Number(await canvas.getAttribute("data-frames"));
            await page.getByRole("button", { name: "Dark Theme" }).click();
            await waitFrames(f);
            assert.equal((await state())[0], 1); // Dark theme active!
            // Sidebar surface pixel flips from light #e2e8f0 to dark #1e293b (30,41,59)!
            assert.deepEqual(await pixel(60, 200), [30, 41, 59]);
            assert.equal(await page.getByRole("button", { name: "Light Theme" }).count(), 1);

            // Step 7: Texture GC check (hideimg drops cached inline textures from 1 -> 0)!
            f = Number(await canvas.getAttribute("data-frames"));
            await page.evaluate(() => window.sendEvent("hideimg"));
            await waitFrames(f);
            assert.equal(await canvas.getAttribute("data-textures"), "0");

            // Step 8: Single WASM instance invariant in stream mode!
            const instanceCount = await page.evaluate(() => window.wasmInstances);
            if (mode === "stream") {
                assert.equal(instanceCount, 1, `Stream mode expected 1 WASM instance, got ${instanceCount}`);
            } else {
                assert.ok(instanceCount >= 10, `Command mode expected >=10 instances, got ${instanceCount}`);
            }

            // Step 9: Clean dispose rejects late asset loads and clears painter caches!
            const disposed = await page.evaluate(() => window.disposeHost());
            assert.equal(disposed.afterDispose, false);
            assert.deepEqual(disposed.stats, { textures: 0, assets: 0, pending: 0, disposed: true });

            assert.deepEqual(errors, [], `Uncaught browser errors in ${mode} mode: ${errors.join("; ")}`);
            console.log(`Chromium full WASM E2E (${mode} mode, instances=${instanceCount}) passed`);
            await page.close();
        }
    } finally {
        await browser.close();
    }
}

(async () => {
    verifyWasiCoreSuites();
    await verifyChromiumHost();
})().catch(err => {
    console.error(err);
    process.exitCode = 1;
});

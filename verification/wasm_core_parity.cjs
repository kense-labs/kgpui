// Full WASM core & conformance parity runner for kgpui.
// Compiles and executes ALL pure-core unit suites (from Makefile TESTS),
// color_roundtrip (16.77M RGB8<->HSLA), 4 browser protocol snapshots,
// all 4 Unicode 17 conformance corpora, and all 8 image decoder reference
// corpora as real wasm32-wasip1 modules under Node WASI preview1.
const assert = require("node:assert/strict");
const { spawn } = require("node:child_process");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const zlib = require("node:zlib");

const [kBin, outDir, rootDir] = process.argv.slice(2);
assert.ok(kBin && outDir && rootDir, "usage: node verification/wasm_core_parity.cjs <kBin> <outDir> <rootDir>");
fs.mkdirSync(outDir, { recursive: true });

const makefile = fs.readFileSync(path.join(rootDir, "Makefile"), "utf8");
const testsMatch = makefile.match(/^TESTS\s*=\s*(.+)$/m);
assert.ok(testsMatch, "Could not parse TESTS from Makefile");
const unitSuites = testsMatch[1].trim().split(/\s+/);

const snapshotSuites = [
    { name: "opacity_browser", golden: "tests/opacity_browser.txt" },
    { name: "text_style_browser", golden: "tests/text_style_browser.txt" },
    { name: "label_flow_browser", golden: "tests/label_flow_browser.txt" },
    { name: "flex_box_browser", contains: "48.0 41.0 90.0 42.0 48.0 41.0 90.0 42.0 34 68 102 fill " },
];

const corpusSuites = [
    { name: "color_roundtrip" },
    { name: "bidi", input: "tests/bidi_cases.txt" },
    { name: "line", gzip: "tests/line_cases.gz" },
    { name: "reorder", gzip: "tests/reorder_cases.txt.gz" },
    { name: "normalization", gzip: "tests/normalization.gz" },
    { name: "png", gzip: "tests/png_cases.gz", expectedGzip: "tests/png_expected.gz" },
    { name: "tiff_cases", gzip: "tests/tiff_cases.gz" },
    { name: "bitmap_cases", gzip: "tests/bitmap_cases.gz" },
    { name: "webp_cases", gzip: "tests/webp_cases.gz" },
    { name: "orientation", gzip: "tests/orientation.gz" },
    { name: "gif_cases", gzip: "tests/gif_cases.gz" },
    { name: "jpeg_cases", gzip: "tests/jpeg_cases.gz" },
    { name: "apng", gzip: "tests/apng_cases.gz" },
];

const allTargets = Array.from(new Set([
    ...unitSuites,
    ...snapshotSuites.map(s => s.name),
    ...corpusSuites.map(s => s.name),
]));

function spawnAsync(cmd, args, { cwd = rootDir, input = null, collectStdout = false } = {}) {
    return new Promise((resolve, reject) => {
        const child = spawn(cmd, args, {
            cwd,
            stdio: [input !== null ? "pipe" : "ignore", collectStdout ? "pipe" : "pipe", "pipe"],
        });
        const outChunks = [];
        const errChunks = [];
        child.stdout.on("data", d => { if (collectStdout) outChunks.push(d); });
        child.stderr.on("data", d => errChunks.push(d));
        child.on("error", reject);
        child.on("close", (code, signal) => {
            if (code !== 0) {
                const errText = Buffer.concat(errChunks).toString("utf8").trim();
                reject(new Error(`${cmd} ${args.join(" ")} failed (code=${code}, signal=${signal}): ${errText}`));
            } else {
                resolve(collectStdout ? Buffer.concat(outChunks) : Buffer.alloc(0));
            }
        });
        if (input !== null) {
            child.stdin.on("error", () => {});
            child.stdin.end(input);
        }
    });
}

async function mapPool(items, concurrency, fn) {
    let idx = 0;
    const workers = Array.from({ length: Math.min(concurrency, items.length) }, async () => {
        while (idx < items.length) {
            const cur = idx++;
            await fn(items[cur], cur);
        }
    });
    await Promise.all(workers);
}

const WASI_EVAL =
    `const {WASI}=require("node:wasi"),fs=require("node:fs");` +
    `const w=new WASI({version:"preview1",args:[process.argv[1]]});` +
    `const m=new WebAssembly.Module(fs.readFileSync(process.argv[1]));` +
    `process.exitCode=w.start(new WebAssembly.Instance(m,{wasi_snapshot_preview1:w.wasiImport}));`;

async function runWasiFile(wasmPath, { input = null, collectStdout = false } = {}) {
    return spawnAsync(process.execPath, ["-e", WASI_EVAL, wasmPath], { input, collectStdout });
}

(async () => {
    const start = Date.now();
    const concurrency = Math.max(2, Math.min(8, os.cpus().length));

    // Pre-compile the WASI runtime once sequentially to avoid parallel clang races on runtime cache.
    const first = allTargets[0];
    await spawnAsync(kBin, ["build", "--target", "wasm32-wasip1", path.join("tests", `${first}.k`), "-o", path.join(outDir, `${first}.wasm`)]);

    // Compile remaining targets in parallel.
    // prepaint's 10K-deep tree test and box_shadow's >16MB raster_cache guard test need >8MB WASM data stack.
    await mapPool(allTargets.slice(1), concurrency, async name => {
        const extra = name === "prepaint"
            ? ["--stack-reserve", "32M"]
            : name === "box_shadow"
                ? ["--stack-reserve", "64M"]
                : [];
        await spawnAsync(kBin, [
            "build", "--target", "wasm32-wasip1", ...extra,
            path.join("tests", `${name}.k`),
            "-o", path.join(outDir, `${name}.wasm`),
        ]);
    });
    const buildSec = ((Date.now() - start) / 1000).toFixed(1);
    console.log(`Built ${allTargets.length} wasm32-wasip1 suites in ${buildSec}s`);

    // 1. Run all unit suites in WASI.
    const runStart = Date.now();
    await mapPool(unitSuites, concurrency, async name => {
        await runWasiFile(path.join(outDir, `${name}.wasm`));
    });
    console.log(`Passed ${unitSuites.length}/${unitSuites.length} unit suites in WASI`);

    // 2. Run browser protocol snapshot suites in WASI and verify exact parity.
    for (const snap of snapshotSuites) {
        const out = (await runWasiFile(path.join(outDir, `${snap.name}.wasm`), { collectStdout: true })).toString("utf8");
        if (snap.golden) {
            const expected = fs.readFileSync(path.join(rootDir, snap.golden), "utf8");
            assert.equal(out, expected, `WASI snapshot mismatch: ${snap.name}`);
        } else if (snap.contains) {
            assert.ok(out.includes(snap.contains), `WASI snapshot missing pattern: ${snap.name}`);
        }
    }
    console.log(`Passed ${snapshotSuites.length}/${snapshotSuites.length} browser protocol snapshots in WASI`);

    // 3. Run color_roundtrip + Unicode 17 + all 8 image decoder reference corpora in WASI.
    await mapPool(corpusSuites, Math.min(4, concurrency), async item => {
        let input = null;
        if (item.input) input = fs.readFileSync(path.join(rootDir, item.input));
        else if (item.gzip) input = zlib.gunzipSync(fs.readFileSync(path.join(rootDir, item.gzip)));
        const out = await runWasiFile(path.join(outDir, `${item.name}.wasm`), {
            input,
            collectStdout: Boolean(item.expectedGzip),
        });
        if (item.expectedGzip) {
            const expected = zlib.gunzipSync(fs.readFileSync(path.join(rootDir, item.expectedGzip)));
            assert.ok(out.equals(expected), `WASI corpus byte mismatch: ${item.name}`);
        }
    });
    const runSec = ((Date.now() - runStart) / 1000).toFixed(1);
    console.log(`Passed ${corpusSuites.length}/${corpusSuites.length} Unicode 17, color & image corpora in WASI (${runSec}s)`);
    console.log(`ALL ${allTargets.length} wasm32-wasip1 suites passed!`);
})().catch(err => {
    console.error(err);
    process.exitCode = 1;
});

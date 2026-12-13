// Playwright test driver only. Run the same fixture natively and through WASI.
const assert = require("node:assert/strict");
const {execFileSync} = require("node:child_process");
const [native, wasm, mode] = process.argv.slice(2);

if (mode === "events" || mode === "html") {
  const {WASI} = require("node:wasi");
  const args = mode === "events" ? [wasm, mode] : [wasm];
  const wasi = new WASI({version: "preview1", args});
  const program = new WebAssembly.Module(require("node:fs").readFileSync(wasm));
  process.exitCode = wasi.start(new WebAssembly.Instance(program, {
    wasi_snapshot_preview1: wasi.wasiImport
  }));
} else {
  run().catch(error => {console.error(error); process.exitCode = 1;});
}

async function run() {
  function replay(input) {
    const options = {input, encoding: "utf8"};
    const html = execFileSync(process.execPath,
      [__filename, native, wasm, input ? "events" : "html"], options);
    assert.equal(execFileSync(native, input ? ["events"] : [], options), html);
    return html;
  }
  const html = replay();
  const browser = await require("playwright").chromium.launch();
  try {
    const page = await browser.newPage();
    if (mode === "groups") {
      const lines = await captureGroups(page, html);
      assert.equal(replay(lines.join("\n") + "\n"), html);
      console.log("Chromium conditional children and stale native/WASI actions passed");
      return;
    }
    await page.setContent('<!doctype html><meta charset="utf-8">' + html);
    await page.locator("[data-focused]").focus();
    const session = await page.context().newCDPSession(page);
    await session.send("Accessibility.enable");
    const {nodes} = await session.send("Accessibility.getFullAXTree");
    const byRole = role => nodes.find(n => n.role.value === role);
    const property = (role, key) => byRole(role).properties.find(p => p.name === key).value;
    assert.equal(property("listbox", "focused").value, true);
    assert.equal(property("listbox", "activedescendant").relatedNodes[0].backendDOMNodeId,
      byRole("option").backendDOMNodeId);
    assert.equal(byRole("option").name.value, "文件 & 'x'");
    assert.equal(property("option", "selected").value, true);
    assert.equal(byRole("slider").value.value, 1.5);
    assert.equal(byRole("slider").description.value, "Scale");
    assert.equal(property("checkbox", "checked").value, "mixed");
    assert.equal(property("checkbox", "disabled").value, true);
    assert.equal(await page.locator("b").count(), 0);
    assert.deepEqual(await page.getByRole("option").boundingBox(),
      {x: 12, y: 10, width: 90, height: 25});
    const field = page.getByRole("textbox", {name: "Note"});
    assert.equal(await field.inputValue(), "\nA😀</textarea>");
    await page.evaluate(() => {
      window.lines = [];
      window.send = (node, op) => {
        const {window: id, epoch, node: key} = node.dataset;
        lines.push([id, epoch, key, op].join(" "));
      };
      document.addEventListener("click", ({target}) => {
        if (target.matches("button")) send(target, "press");
      });
      document.addEventListener("input", ({target}) => {
        if (target.type === "range") send(target, "number " + target.value);
        if (target.matches("textarea")) {
          const bytes = new TextEncoder().encode(target.value);
          send(target, "value " + btoa(String.fromCharCode(...bytes)));
        }
      });
    });
    await page.getByRole("button", {name: 'Run <b> "ok"'}).click();
    await page.getByRole("slider", {name: "Zoom"}).press("ArrowRight");
    await field.fill("x😀y");
    const lines = await field.evaluate(el => new Promise(resolve => {
      el.addEventListener("select", () => {
        const pair = [el.selectionStart, el.selectionEnd];
        if (el.selectionDirection === "backward") pair.reverse();
        send(el, "select " + pair.join(" "));
        resolve(lines);
      }, {once: true});
      el.setSelectionRange(1, 3, "backward");
    }));
    assert.deepEqual(lines, ["7 1 5 press", "7 1 3 number 1.75",
      "7 1 6 value ePCfmIB5", "7 1 6 select 3 1"]);
    assert.equal(replay(lines.join("\n") + "\n"), html);
    console.log("Chromium accessibility and native/WASI replay passed");
  } finally {
    await browser.close();
  }
}

async function captureGroups(page, html) {
  const frames = html.trimEnd().split("\n");
  assert.equal(frames.length, 3);
  await page.setContent('<!doctype html><meta charset="utf-8"><main></main>');
  await page.evaluate(() => {
    window.events = [];
    document.addEventListener("click", ({target}) => {
      const {window: id, epoch, node} = target.dataset;
      events.push([id, epoch, node, "press"].join(" "));
    });
  });
  for (const [index, fragment] of frames.entries()) {
    const expanded = index === 1;
    await page.locator("main").evaluate((entry, text) => {
      entry.innerHTML = text;
      entry.querySelector("[data-focused]")?.focus();
    }, fragment);
    const toggle = page.getByRole("button", {name: expanded ? "Less" : "More", expanded});
    assert.equal(await toggle.count(), 1);
    if (index) assert.ok(await toggle.evaluate(el => el === document.activeElement));
    const save = page.getByRole("button", {name: "Save"});
    const remove = page.getByRole("button", {name: "Remove"});
    assert.equal(await remove.count(), expanded ? 1 : 0);
    assert.equal((await save.boundingBox()).x, expanded ? 180 : 90);
    if (index === 0) await toggle.click();
    if (index === 1) {
      await page.keyboard.press("Enter");
      // Simulate a second action in flight before the new frame arrives.
      await remove.click();
    }
    if (index === 2) await save.click();
  }
  const lines = await page.evaluate(() => events);
  assert.deepEqual(lines, [
    "6 1 4503599627370496 press", "6 2 4503599627370496 press",
    "6 2 4503599627370498 press", "6 3 4503599627370497 press"
  ]);
  return lines;
}

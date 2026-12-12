import kgpui from "..";
import kgpui.windows;
import gfx;
import os;
import std;

fn build(tree: kgpui::Tree&) {
    let root = tree.add(-1, 1, kgpui::Style { inset_x: 20, inset_y: 20, .. });
    let button = tree.add(root, 2, kgpui::Style { basis: 60, .. });
    tree.interact(button, true, true);
}
fn update(s: windows::Surface&, app: kgpui::App<i64>&, tree: kgpui::Tree&, scene: kgpui::Scene&) {
    let keys = [kgpui::Binding { 0, gfx::scancode("R"), 0, 3 }];
    if !s.begin_frame(app, tree, keys) { return; }
    for action in s.actions {
        if action == 2 { app.set_global(app.globals + 1); }
        if action == 3 { app.set_global(0); }
    }
    let dirty = app.take_frame(s.owner);
    if dirty {
        scene.reset();
        let state = app.entries[s.owner.slot].value.input;
        let ink = kgpui::gray(255);
        let fill = if state.hover == 2 { kgpui::Color { 20, 90, 180 } } else { kgpui::gray(20) };
        scene.draw(s.viewport, s.viewport, ink, kgpui::Paint.Fill { 0 });
        let face = kgpui::Face { fill: fill, border: fill, ink: ink, radius: 8, outline: state.keyboard && state.focus == 2, .. };
        scene.surface(tree.nodes[1], face, str("Shared clicks   ", app.globals), fill);
    }
    if !s.finish_frame(app, scene, dirty) { s.close(app); }
}
fn main() {
    if windows::serve() { return; }
    let argv = args();
    let smoke = argv.len == 2 && argv[1] == "--smoke";
    var app = kgpui::App<i64> { .. };
    var first = windows::Surface { .. };
    var second = windows::Surface { .. };
    if !first.open(app, 1, "First", 300, 120, smoke) { abort("Could not open first window"); }
    defer first.close(app);
    if !second.open(app, 1, "Second", 340, 150, smoke) { abort("Could not open second window"); }
    defer second.close(app);
    var a = kgpui::Tree { .. };
    var b = kgpui::Tree { .. };
    build(a);
    build(b);
    var scene = kgpui::Scene { .. };
    if smoke { assert(first.inject_click(40, 40)); }
    var frames = 0;
    while first.process > 0 || second.process > 0 {
        first.update(app, a, scene);
        second.update(app, b, scene);
        if smoke {
            if frames == 0 { assert(app.globals == 1 && second.inject_key("R")); }
            else { assert(app.globals == 0); break; }
            frames++;
        } else { sleep_ms(5); }
    }
    if smoke { assert(frames == 1 && first.process > 0 && second.process > 0); }
}

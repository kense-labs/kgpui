import kgpui from "..";
import kgpui.windows;
import gfx;
import std;
import os;

// Use real child processes and GPU surfaces. The test adapter supplies
// controlled observations through the same input poll as AppKit.
fn child() {
    windows::run_child(desktop::Fonts { faces: [], .. }) { kind, bar, index, commands, batch =>
        if kind != windows::POLL_INPUT { false }
        else {
            var sample = batch.visibility;
            if !sample.known { sample = kgpui::WindowVisibility { true, false, true }; }
            for e in gfx::events() {
                if e.kind != gfx::EVENT_KEY || !e.down { continue; }
                if e.scancode == gfx::scancode("M") { sample.minimized = true; }
                if e.scancode == gfx::scancode("R") { sample.minimized = false; }
                if e.scancode == gfx::scancode("O") { sample.occluded = true; }
                if e.scancode == gfx::scancode("E") { sample.occluded = false; }
            }
            batch.observe_visibility(sample);
            batch.capture_plain()
        }
    }
}
fn color(scene: kgpui::Scene&, rect: kgpui::Rect, value: u8) {
    scene.reset();
    scene.draw(rect, rect, kgpui::gray(value), kgpui::Paint.Fill { 0 });
}
fn verify_pixel(s: windows::Surface&, expected: u8) {
    var pixels: u8[>..] = [];
    assert(s.read_pixels(pixels) && pixels[0] == expected);
}
fn main() {
    if windows::is_child() { child(); return; }
    var app = kgpui::App<bool> { .. };
    var s = windows::Surface { .. };
    assert(s.open(app, 1, "Visibility", 128, 96, true));
    defer s.close(app);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    var scene = kgpui::Scene { .. };
    let owner = s.owner;
    let ticket = app.on_next_frame(owner, fn[value: i64 = 41](c: kgpui::FrameContext) -> kgpui::FrameEffect {
        kgpui::FrameEffect { value: value, action: 15, .. }
    });
    assert(ticket > 0);
    assert(s.begin_frame(app, tree, []) && s.visibility.occluded);
    assert(s.frame_events.len == 0 && app.frames.len == 1 && !app.take_frame(owner) && app.wait_ms(0) == -1);
    assert(s.finish_frame(app, scene, false) && !s.cached);
    assert(s.inject_key("E") && s.begin_frame(app, tree, []));
    assert(s.resumed && app.take_frame(owner) && !app.take_frame(owner));
    assert(s.frame_events.len == 1 && s.frame_events[0].context.serial == ticket && app.frames.len == 0);
    assert(s.frame_events[0].effect.action == 15 && s.frame_events[0].context.now_ms >= 0);
    color(scene, s.viewport, s.frame_events[0].effect.value as u8);
    assert(s.finish_frame(app, scene));
    verify_pixel(s, 41);
    app.entries[owner.slot].value.input.capture = 8;
    app.entries[owner.slot].value.input.hover = 8;
    let keys = [kgpui::Binding { 0, gfx::scancode("O"), 0, 10 }];
    assert(s.inject_key("O") && s.begin_frame(app, tree, keys));
    assert(!s.focused && s.actions.len == 0 && !app.take_frame(owner));
    let state = app.entries[owner.slot].value.input;
    assert(state.capture == 0 && state.hover == 0);
    color(scene, s.viewport, 99);
    assert(s.finish_frame(app, scene));
    sleep_ms(70);
    verify_pixel(s, 41);
    assert(s.inject_key("M") && s.begin_frame(app, tree, []));
    assert(s.visibility.occluded && s.visibility.minimized && !app.take_frame(owner));
    assert(s.finish_frame(app, scene, false));
    assert(s.inject_key("R") && s.begin_frame(app, tree, []));
    assert(s.visibility.occluded && !s.visibility.minimized && !app.take_frame(owner));
    assert(s.finish_frame(app, scene, false));
    verify_pixel(s, 41);
    assert(s.inject_key("E") && s.begin_frame(app, tree, []));
    assert(s.resumed && app.take_frame(owner) && !app.take_frame(owner));
    assert(s.finish_frame(app, scene, false));
    verify_pixel(s, 99);
    assert(s.begin_frame(app, tree, []) && !s.resumed && !app.take_frame(owner));
    assert(s.finish_frame(app, scene, false));
    // An idle poll may observe cover and recovery between requests.
    // Shortcut injection synchronously pumps pending key events in the child.
    assert(s.inject_key("O"));
    assert(s.inject_shortcut("A", 0));
    assert(s.inject_key("E") && s.begin_frame(app, tree, []));
    assert(s.resumed && app.take_frame(owner));
    assert(s.finish_frame(app, scene, false));
    s.close(app);
    assert(!s.visibility.known && !app.drawable_window(owner));
    print("Occluded first frame, capture release, minimized restore, idle GPU suppression and retained scene passed");
}

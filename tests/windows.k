import kgpui from "..";
import kgpui.windows;
import gfx;
import std;
import os;
fn main() {
    let font, ok = kgpui::truetype(embed_file("tiny4.ttf"));
    assert(ok);
    let faces = [font];
    if windows::serve(desktop::Fonts { faces: faces, revision: 1, .. }) { return; }
    codec();
    var app = kgpui::App<bool> { .. };
    var a = windows::Surface { .. };
    var b = windows::Surface { .. };
    assert(a.open(app, 1, "First", 180, 120, true));
    defer a.close(app);
    assert(b.open(app, 2, "Second", 200, 140, true));
    defer b.close(app);
    var displays: kgpui::DisplayInfo[>..<] = [];
    assert(!a.list_displays(app, displays) && !a.request_window(app, kgpui::WindowRequest { kgpui::WindowOp.Resize, 180, 110 }));
    // The portable child declines optional menus and keeps serving frames.
    assert(!a.install_file_drops(app, []) && !a.accepts_files);
    var unsupported = kgpui::MenuBar { .. };
    assert(unsupported.add_menu(-1, "Test") == 0);
    assert(!a.set_menus(app, unsupported) && a.menu_route.generation == 0);
    var snapshot = kgpui::Semantics { .. };
    snapshot.begin_semantics();
    assert(snapshot.add_semantic(kgpui::SemanticNode { id: 1, parent: -1, role: kgpui::Role.Group, bounds: kgpui::Rect { 0, 0, 80, 80 }, .. }, "Test") == 0);
    assert(!a.publish_accessibility(app, snapshot) && a.ax_version == 0);
    var one = kgpui::Tree { .. };
    let root = one.add(-1, 1, kgpui::Style { .. });
    let child = one.add(root, 10, kgpui::Style { basis: 80, .. });
    one.interact(child, true, true);
    one.nodes[child].cursor_style = kgpui::CursorStyle.PointingHand;
    var two = kgpui::Tree { .. };
    let second = two.add(-1, 2, kgpui::Style { .. });
    let button = two.add(second, 20, kgpui::Style { basis: 80, .. });
    two.interact(button, true, true);
    two.nodes[button].cursor_style = kgpui::CursorStyle.IBeam;
    b.cursor.policy.mode = kgpui::CursorHideMode.OnTypingAndAction;
    let field = two.add(second, 22, kgpui::Style { basis: 40, .. });
    two.interact(field, true, true);
    var scene = kgpui::Scene { .. };
    let bindings = [kgpui::Binding { 2, gfx::scancode("R"), 0, 21 }];
    assert(!a.begin_frame(app, two, bindings));
    let asset = kgpui::Asset { 7, 1, 1, 1 };
    let pixel = [90 as u8, 50, 160, 255];
    assert(a.upload_asset(asset, pixel));
    assert(!a.upload_asset(asset, pixel[..3]));
    assert(one.attach_listener(kgpui::EventListener { owner: child, id: 41, kind: kgpui::EventKind.Click, phase: kgpui::Phase.Bubble, .. }));
    assert(two.attach_listener(kgpui::EventListener { owner: button, id: 42, kind: kgpui::EventKind.KeyDown, phase: kgpui::Phase.Bubble, .. }));
    assert(a.inject_click(32, 30));
    assert(b.inject_click(30, 40));
    assert(b.inject_key("R"));
    var trace: i64[>..<] = [];
    let first_ready = a.begin_element_frame(app, one) { id, event =>
        assert(event.current == 10);
        trace.push(id);
        kgpui::EventReply { action: 77, prevent: true, .. }
    };
    let second_ready = b.begin_element_frame(app, two, bindings) { id, event =>
        assert(event.current == 20 && event.code == gfx::scancode("R"));
        trace.push(id);
        kgpui::EventReply { action: 78, .. }
    };
    assert(first_ready && second_ready && trace == [41, 42]);
    assert(a.cursor.applied == gfx::CURSOR_POINTER && b.cursor.applied == gfx::CURSOR_TEXT);
    assert(a.is_cursor_visible() && !b.is_cursor_visible());
    assert(a.hide_cursor_until_mouse_moves() && !a.is_cursor_visible());
    scene.draw(a.viewport, a.viewport, kgpui::gray(30), kgpui::Paint.Fill { 0 });
    assert(scene.image_asset(a.viewport, kgpui::Rect { 20, 20, 16, 16 }, asset, kgpui::Fit.Fill));
    scene.label(a.viewport, kgpui::Rect { 50, 20, 20, 20 }, kgpui::gray(255), "O", 20, true);
    assert(a.finish_frame(app, scene));
    scene.reset();
    scene.draw(b.viewport, b.viewport, kgpui::gray(200), kgpui::Paint.Fill { 0 });
    assert(b.finish_frame(app, scene));
    var p: u8[>..] = [];
    var q: u8[>..] = [];
    assert(a.read_pixels(p) && b.read_pixels(q));
    assert(a.process != b.process && !kgpui::same_window(a.owner, b.owner));
    assert(a.actions == [77]);
    assert(b.actions == [20, 78, 21]);
    let w = a.viewport.w as i64;
    assert(p[4 * (24 * w + 24)] == 90 && p[4 * (24 * w + 24) + 2] == 160);
    assert(p[4 * (22 * w + 52)] == 255 && p[4 * (28 * w + 58)] == 30);
    assert(p[4000] == 30 && q[4000] == 200);
    var router = kgpui::KeyRouter { .. };
    var map = kgpui::Keymap { .. };
    var contexts = kgpui::KeyContexts { .. };
    var replay: kgpui::Key[>..<] = [];
    let key = kgpui::Key { gfx::scancode("R"), 0 };
    assert(map.bind_keys([key, key], 80, "Editor") && contexts.push_context("Editor"));
    for i in 2 {
        assert(b.inject_key("R"));
        let ready = b.begin_mapped_frame(app, two, router, map, contexts, replay, i * 50, 91, bindings) { id, event =>
            assert(id == 42 && event.current == 20);
            kgpui::EventReply { action: 79, .. }
        };
        assert(ready && replay.len == 0 && a.actions == [77]);
        if i == 0 { assert(b.actions == [79] && router.prefix.len == 1); }
        else { assert(b.actions == [79, 80] && router.prefix.len == 0 && app.timers.len == 0); }
        assert(b.finish_frame(app, scene, false));
    }
    assert(a.set_title("First updated") && b.text_input(true) && b.text_input(false));
    assert(!b.inject_preedit("unsupported"));
    assert(!b.finish_frame(app, scene));
    assert(a.inject_click(33, 31));
    assert(a.begin_frame(app, one, bindings));
    assert(!a.begin_frame(app, one, bindings));
    assert(a.is_cursor_visible() && !b.is_cursor_visible());
    assert(a.finish_frame(app, scene, false));
    var cached: u8[>..] = [];
    assert(a.read_pixels(cached) && cached == p);
    assert(a.unload_asset(7) && !a.unload_asset(7));
    let first = a.owner;
    let process = a.process;
    assert(a.request_close());
    assert(!a.begin_frame(app, one, bindings));
    assert(!kgpui::valid(app.entries, first) && proc_poll(process, 0) == -1);
    assert(b.begin_frame(app, two, bindings));
    assert(b.finish_frame(app, scene, false));
    assert(a.open(app, 1, "Replacement", 140, 90, true));
    assert(a.is_cursor_visible() && a.cursor.applied == -1);
    assert(a.owner.slot == first.slot && a.owner.generation != first.generation);
    assert(!app.request_frame(first));
    assert(a.begin_frame(app, one, bindings));
    let old = a.owner;
    assert(app.close_window(old));
    let next = app.open_window(3);
    assert(!a.finish_frame(app, scene) && a.process == 0 && app.drawable_window(next));
    assert(app.close_window(next));
    assert(b.text_input(true));
    var editor = kgpui::Editor { .. };
    var other = kgpui::Editor { .. };
    assert(editor.load_text("old") && editor.select_range(3, 0) && editor.compose("zhong"));
    assert(other.load_text(""));
    assert(b.inject_click(30, 30));
    assert(b.inject_text("中文👩‍💻"));
    assert(b.inject_click(30, 95));
    assert(b.inject_text("é"));
    assert(b.begin_frame(app, two, bindings));
    assert(b.edit_frame(app, 22, other) && other.text == "é");
    assert(b.edit_frame(app, 20, editor) && editor.text == "中文👩‍💻");
    assert(!b.edit_frame(app, 20, editor));
    assert(editor.undo() && editor.text == "old" && editor.selection.anchor == 3 && editor.selection.cursor == 0);
    assert(other.undo() && other.text.len == 0);
    assert(b.finish_frame(app, scene, false));
    assert(other.compose("pending") && b.inject_click(10, 10));
    assert(b.begin_frame(app, two, bindings));
    assert(b.edit_frame(app, 22, other) && !other.composing && other.text.len == 0);
    assert(b.finish_frame(app, scene, false));
    let crashed = b.process;
    assert(proc_kill(crashed, 9));
    sleep_ms(60);
    assert(!b.begin_frame(app, two, bindings));
    assert(!kgpui::valid(app.entries, b.owner) && proc_poll(crashed, 0) == -1);
    print("Native windows, scoped actions, independent GPU frames, replay and teardown passed");
}

fn codec() {
    var scene = kgpui::Scene { .. };
    let clip = kgpui::Rect { 2, 3, 200, 50 };
    let r = kgpui::Rect { 11, 17, 91, 31 };
    let color = kgpui::Color { 44, 66, 88 };
    scene.draw(clip, r, color, kgpui::Paint.Fill { 2 });
    scene.draw(clip, r, color, kgpui::Paint.Stroke { 3, 1 });
    scene.draw(clip, r, color, kgpui::Paint.Line { 1.5 });
    scene.draw(clip, r, color, kgpui::Paint.Ellipse);
    scene.draw(clip, r, color, kgpui::Paint.Gradient { kgpui::gray(50), true });
    let points = [kgpui::Point { 0, -1 }, kgpui::Point { 3, 4 }];
    scene.path(clip, r, color, points, 2, 0.5);
    scene.label(clip, r, color, "窗口", 16, false, false, true, 650, true);
    let rgba = [255 as u8, 33, 99, 255];
    assert(scene.image_rgba(clip, r, 42, 1, 1, 1, rgba));
    assert(scene.image_asset(clip, r, kgpui::Asset { 9, 1, 8, 8 }, kgpui::Fit.Fill));
    var data: u8[>..] = [];
    var decoded = kgpui::Scene { .. };
    for i in scene.commands.len { scene.commands[i].opacity = (i as f32) / 8; }
    assert(windows::encode_scene(scene, data) && windows::decode_scene(data, decoded));
    for i in scene.commands.len { assert(decoded.commands[i].opacity == scene.commands[i].opacity); }
    var copy: u8[>..] = [];
    assert(windows::encode_scene(decoded, copy) && data == copy);
    for n in data.len { assert(!windows::decode_scene(data[..n], decoded)); }
    data.push(0);
    assert(!windows::decode_scene(data, decoded));
    assert(decoded.commands.len == 9 && decoded.bytes.len == 10 && decoded.points.len == 2);
}

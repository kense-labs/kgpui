import kgpui from "..";
import kgpui.macos_ime;
import gfx;
import ffi;
import math;
import std;
extern ptr fn push_event(fp: u64, event: u64) -> u8;

extern ptr fn read_area(fp: u64, window: u64, rect: u64, cursor: u64) -> u8;
fn check_area(input: macos_ime::Input&, host: desktop::Host&) {
    let p = ffi::alloc(20);
    defer ffi::free(p);
    let dim = macos_ime::window_size(input.dimensions, input.window, p, p + 4);
    assert(dim != 0);
    let sx = ffi::load_i32(p) / host.viewport.w;
    let sy = ffi::load_i32(p + 4) / host.viewport.h;
    assert(!input.candidate_area(host, kgpui::Rect { 0, 0, 1, -1 }));
    assert(input.candidate_area(host, kgpui::Rect { 12, 14, 1, 20 }));
    assert(read_area(macos_ime::symbol("SDL_GetTextInputArea"), input.window, p, p + 16) != 0);
    assert(ffi::load_i32(p) == (12 * sx) as i32 && ffi::load_i32(p + 4) == (14 * sy) as i32);
    assert(ffi::load_i32(p + 8) >= 1 && ffi::load_i32(p + 12) == max(1, (20 * sy) as i32));
}
fn send(kind: u32, value: const u8[:], start: i32 = 0, length: i32 = 0) {
    let p = ffi::alloc(128);
    defer ffi::free(p);
    for i in 16 { ffi::store_u64(p + (i * 8) as u64, 0); }
    ffi::store_u32(p, kind);
    ffi::store_u32(p + 16, macos_ime::active_window);
    ffi::store_u64(p + 24, ffi::slice_ptr(value));
    ffi::store_i32(p + 32, start);
    ffi::store_i32(p + 36, length);
    assert(push_event(macos_ime::symbol("SDL_PushEvent"), p) != 0);
}
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("IME", 200, 120, false, true));
    defer host.close(images);
    var input = macos_ime::Input { .. };
    assert(input.open(host));
    defer input.close();
    var scene = kgpui::Scene { .. };
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 100, kgpui::Style { .. });
    for id in [1, 2] {
        let node = tree.add(root, id, kgpui::Style { basis: 40, .. });
        tree.interact(node, true, true);
    }
    var editor = kgpui::Editor { .. };
    assert(editor.load_text("Z"));
    assert(gfx::inject_focus(true));
    assert(input.begin_frame(host, tree, []));
    assert(gfx::focused());
    host.state.focus = 1;
    assert(host.finish_frame(scene, images));
    send(0x302, "😀拼\0", 1, 1);
    assert(input.begin_frame(host, tree, []));
    assert(input.edit_frame(host, 1, editor) && !input.edit_frame(host, 1, editor));
    assert(editor.composing && editor.selected_text_range().anchor == 2 && editor.selected_text_range().cursor == 3);
    check_area(input, host);
    var display = kgpui::Editor { .. };
    var layout = kgpui::TextLayout { .. };
    assert(editor.preview(display) && display.text == "😀拼Z");
    let measured = layout.typeset(display, 100, 20) { cluster => 10.0 };
    scene.draw(host.viewport, host.viewport, kgpui::gray(10), kgpui::Paint.Fill { 0 });
    assert(measured && layout.underline_marked_text(display, editor.marked_text_range(), scene, kgpui::Point { .. }, host.viewport, kgpui::gray(210)));
    assert(host.finish_frame(scene, images));
    let pixels = gfx::read_pixels(gfx::screen());
    let line = (19 * (host.viewport.w as i64) + 5) * 4;
    assert(pixels[line] == 210 && pixels[line + 100] == 10);
    send(0x302, "\0");
    send(0x303, "中文\0");
    send(0x302, "候选\0", 1, 0);
    assert(input.begin_frame(host, tree, []) && input.edit_frame(host, 1, editor));
    assert(editor.text == "中文Z" && editor.composing && editor.history.len == 1);
    assert(host.finish_frame(scene, images));
    var other = kgpui::Editor { .. };
    assert(other.load_text("") && gfx::inject_key("Tab", true) && gfx::inject_key("Tab", false));
    send(0x302, "他\0", 1, 0);
    assert(input.begin_frame(host, tree, []) && input.synchronized && host.state.focus == 2);
    assert(input.edit_frame(host, 2, other) && other.composing);
    assert(input.edit_frame(host, 1, editor) && !editor.composing && editor.undo() && editor.text == "Z");
    assert(host.finish_frame(scene, images));
    send(0x302, "a\0", 2, 0);
    assert(input.begin_frame(host, tree, []) && !input.edit_frame(host, 2, other));
    assert(other.preview(display) && display.text == "他");
    assert(host.finish_frame(scene, images));
    // gfx synthetic text bypasses SDL_TEXT_INPUT. Reject ambiguous marks
    // while retaining the independently routed committed character.
    send(0x302, "stale\0");
    assert(gfx::inject_text("X") && input.begin_frame(host, tree, []) && !input.synchronized);
    assert(input.edit_frame(host, 2, other) && other.text == "X" && !other.composing);
    assert(host.finish_frame(scene, images));
    send(0x302, "Y\0", -1, -1);
    assert(input.begin_frame(host, tree, []) && input.edit_frame(host, 2, other) && other.composing);
    assert(host.finish_frame(scene, images));
    assert(gfx::inject_focus(false) && input.begin_frame(host, tree, []));
    assert(input.edit_frame(host, 2, other) && !other.composing && other.text == "X");
    assert(host.finish_frame(scene, images));
    var second = macos_ime::Input { .. };
    assert(!second.open(host));
    input.close();
    assert(second.open(host));
    second.close();
    print("SDL preedit, focus routing, undo, candidate bounds and GPU underline passed");
}

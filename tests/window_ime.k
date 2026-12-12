import kgpui from "..";
import kgpui.macos_windows;
import gfx;
import std;

fn fields(tree: kgpui::Tree&) {
    let root = tree.add(-1, 1, kgpui::Style { .. });
    for id in [10, 20] {
        let field = tree.add(root, id, kgpui::Style { basis: 50, .. });
        tree.interact(field, true, true);
    }
}
fn render(s: windows::Surface&, app: kgpui::App<bool>&, editor: kgpui::Editor&) {
    var scene = kgpui::Scene { .. };
    scene.draw(s.viewport, s.viewport, kgpui::gray(10), kgpui::Paint.Fill { 0 });
    if editor.composing {
        var display = kgpui::Editor { .. };
        var layout = kgpui::TextLayout { .. };
        assert(editor.preview(display));
        let measured = layout.typeset(display, 120, 20) { cluster => 10.0 };
        assert(measured && layout.underline_marked_text(display, editor.marked_text_range(), scene, kgpui::Point { .. }, s.viewport, kgpui::gray(210)));
    }
    assert(s.finish_frame(app, scene));
    var pixels: u8[>..] = [];
    assert(s.read_pixels(pixels));
    let line = (19 * (s.viewport.w as i64) + 5) * 4;
    assert(pixels[line] == (if editor.composing { 210 } else { 10 }));
}
fn main() {
    if macos_windows::serve() { return; }
    var app = kgpui::App<bool> { .. };
    var a = windows::Surface { .. };
    var b = windows::Surface { .. };
    assert(a.open(app, 1, "IME A", 180, 120, true));
    defer a.close(app);
    assert(b.open(app, 1, "IME B", 160, 110, true));
    defer b.close(app);
    var first = kgpui::Tree { .. };
    var second = kgpui::Tree { .. };
    fields(first);
    fields(second);
    var left = kgpui::Editor { .. };
    var right = kgpui::Editor { .. };
    var next = kgpui::Editor { .. };
    assert(left.load_text("old") && left.select_range(3, 0) && right.load_text("") && next.load_text(""));
    assert(!a.inject_preedit("Before") && a.text_input(true) && b.text_input(true));
    assert(!a.inject_preedit("😀", 2, 0) && !a.inject_preedit("X\0Y"));
    assert(a.inject_click(10, 10) && b.inject_click(10, 10));
    assert(a.inject_preedit("first") && b.inject_preedit("か", 0, 1));
    assert(a.inject_preedit("😀拼", 1, 1));
    assert(first.attach_listener(kgpui::EventListener { owner: 1, id: 51, kind: kgpui::EventKind.FocusIn, phase: kgpui::Phase.Capture, .. }));
    let ready = a.begin_element_frame(app, first) { id, event =>
        assert(event.current == 10);
        kgpui::EventReply { action: id, .. }
    };
    assert(ready && a.actions == [51, 10] && a.marks.len == 2);
    assert(a.edit_frame(app, 10, left) && !a.edit_frame(app, 10, left));
    assert(left.text == "old" && left.preedit == "😀拼" && left.selected_text_range().anchor == 2 && left.selected_text_range().cursor == 3);
    let caret = kgpui::Rect { 15, 11, 1, 20 };
    assert(!a.candidate_area(app, 20, caret) && a.candidate_area(app, 10, caret));
    a.render(app, left);
    assert(!a.candidate_area(app, 10, caret));
    assert(a.inject_preedit("") && a.inject_text("中文") && a.inject_click(10, 70) && a.inject_preedit("ni", 2, 0));
    assert(a.begin_frame(app, first, []));
    assert(a.edit_frame(app, 20, next) && next.preedit == "ni");
    assert(a.edit_frame(app, 10, left) && !left.composing && left.text == "中文" && left.history.len == 1);
    assert(left.undo() && left.text == "old" && left.selection.anchor == 3 && left.selection.cursor == 0);
    assert(a.candidate_area(app, 20, caret));
    a.render(app, next);
    assert(b.begin_frame(app, second, []) && b.marks.len == 1 && b.next_edit_target() == 10);
    assert(b.edit_frame(app, 10, right, false, true) && right.preedit == "か" && b.next_edit_target() == 0);
    b.render(app, right);
    // Activating B clears A's focus, even if both hidden graphics
    // windows still report focused. No preedit can follow stale focus.
    assert(a.inject_preedit("late") && a.begin_frame(app, first, []));
    assert(a.edit_frame(app, 20, next) && !next.composing && next.text.len == 0);
    assert(!a.candidate_area(app, 20, caret));
    a.render(app, next);
    assert(b.text_input(false) && b.begin_frame(app, second, []));
    assert(b.edit_frame(app, 10, right) && !right.composing && right.history.len == 0);
    assert(!b.candidate_area(app, 10, caret));
    b.render(app, right);
    assert(a.inject_preedit("queued"));
    let old = a.owner;
    a.close(app);
    assert(a.marks.len == 0 && a.mark_bytes.len == 0);
    assert(a.open(app, 1, "Replacement", 160, 110, true) && !kgpui::same_window(old, a.owner));
    assert(a.text_input(true) && a.inject_click(10, 10) && a.begin_frame(app, first, []));
    assert(a.marks.len == 0 && !a.edit_frame(app, 10, left));
    a.render(app, left);
    print("Two native IME children, caret, focus, GPU underline, undo and window replacement passed");
}

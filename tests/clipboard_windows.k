import kgpui from "..";
import kgpui.windows;
import gfx;
import std;

fn main() {
    if windows::serve() { return; }
    var app = kgpui::App<bool> { .. };
    var surface = windows::Surface { .. };
    assert(surface.open(app, 1, "Clipboard", 160, 120, false, true));
    defer surface.close(app);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    for id in 2..4 {
        let node = tree.add(root, id, kgpui::Style { basis: 60, .. });
        tree.interact(node, true, true);
    }
    var scene = kgpui::Scene { .. };
    var keys: kgpui::Binding[>..<] = [];
    var first = kgpui::Editor { .. };
    var second = kgpui::Editor { .. };
    assert(first.load_text("A👩‍💻中文B") && first.select_range(4, 1));
    assert(second.load_text("x") && second.select_range(1, 1));
    var out: u8[>..] = [];
    assert(surface.set_clipboard_text("old"));
    assert(!surface.set_clipboard_text("bad\0text"));
    assert(surface.clipboard_text(out) && out == "old");
    assert(surface.inject_click(15, 15));
    assert(surface.inject_shortcut("X", gfx::MOD_GUI));
    assert(surface.inject_click(15, 85));
    assert(surface.inject_shortcut("V", gfx::MOD_CTRL));
    assert(surface.inject_shortcut("A", gfx::MOD_CTRL));
    assert(surface.inject_shortcut("C", gfx::MOD_CTRL));
    assert(surface.inject_click(15, 15));
    assert(surface.inject_shortcut("V", gfx::MOD_GUI));
    assert(surface.begin_frame(app, tree, keys));
    assert(!surface.edit_frame(app, 3, second, false, true));
    var calls = 0;
    while surface.next_edit_target() != 0 {
        calls++;
        assert(calls <= 10);
        if surface.next_edit_target() == 2 {
            let changed = surface.edit_frame(app, 2, first, false, true);
        } else {
            assert(surface.next_edit_target() == 3);
            let changed = surface.edit_frame(app, 3, second, false, true);
        }
    }
    assert(first.text == "Ax👩‍💻中文B" && second.text == "x👩‍💻中文");
    assert(surface.clipboard_text(out) && out == "x👩‍💻中文");
    assert(first.undo() && first.text == "AB");
    assert(first.undo() && first.text == "A👩‍💻中文B" && first.selection.anchor == 4 && first.selection.cursor == 1);
    assert(second.undo() && second.text == "x");
    scene.draw(surface.viewport, surface.viewport, kgpui::gray(20), kgpui::Paint.Fill { 0 });
    assert(surface.finish_frame(app, scene));
    assert(surface.set_clipboard_text("a\r\nb"));
    assert(surface.inject_shortcut("V", gfx::MOD_CTRL));
    assert(surface.begin_frame(app, tree, keys));
    assert(surface.edit_frame(app, 2, first, true) && first.text == "AabB");
    assert(!surface.edit_frame(app, 2, first, true));
    assert(surface.finish_frame(app, scene, false));
    keys.push(kgpui::Binding { 2, gfx::scancode("X"), gfx::MOD_CTRL, 55 });
    assert(first.select_range(0, 1) && surface.inject_shortcut("X", gfx::MOD_CTRL));
    assert(surface.begin_frame(app, tree, keys));
    assert(surface.actions.len == 1 && surface.actions[0] == 55);
    assert(!surface.edit_frame(app, 2, first) && first.text == "AabB");
    assert(surface.finish_frame(app, scene, false));
    assert(surface.set_clipboard_text("") && !surface.clipboard_text(out));
    surface.close(app);
    assert(!surface.clipboard_text(out) && !surface.set_clipboard_text("closed"));
    assert(out == "x👩‍💻中文");
    print("Child clipboard, ordered cut/paste/copy across fields and undo passed");
}

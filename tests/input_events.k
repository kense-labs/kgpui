import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;

fn main() {
    assert(gfx::open_headless(200, 120));
    defer gfx::close();
    var editor = kgpui::Editor { .. };
    assert(editor.load_text("Z") && editor.compose("a"));
    gfx::text_input(true);
    assert(gfx::inject_text("中文👩‍💻é") && gfx::frame());
    assert(desktop::edit_batch(editor, gfx::events()));
    assert(editor.text == "中文👩‍💻éZ" && editor.history.len == 1 && !editor.composing);
    assert(editor.undo() && editor.text == "Z");
    let line = [
        gfx::Event { kind: gfx::EVENT_TEXT, codepoint: 97, .. },
        gfx::Event { kind: gfx::EVENT_TEXT, codepoint: 10, .. },
        gfx::Event { kind: gfx::EVENT_TEXT, codepoint: 98, .. },
        gfx::Event { kind: gfx::EVENT_KEY, scancode: gfx::scancode("Left") as i32, down: true, .. },
        gfx::Event { kind: gfx::EVENT_TEXT, codepoint: 99, .. },
        gfx::Event { kind: gfx::EVENT_FOCUS_LOST, .. },
        gfx::Event { kind: gfx::EVENT_TEXT, codepoint: 100, .. },
    ];
    assert(desktop::edit_batch(editor, line, true) && editor.text == "acbZ");
    assert(editor.undo() && editor.text == "abZ" && editor.undo() && editor.text == "Z");
    assert(editor.compose("x") && desktop::edit_batch(editor, line[5..]) && !editor.composing);
    assert(editor.text == "Z");
    assert(desktop::edit_batch(editor, line[..3]) && editor.text == "a\nbZ");
    assert(editor.undo() && editor.text == "Z");
    var display = kgpui::Editor { .. };
    assert(editor.compose_scalars("中文", 1, 0) && editor.preview(display));
    var layout = kgpui::TextLayout { .. };
    let ready = layout.typeset(display, 30, 20) { cluster => 10.0 };
    var scene = kgpui::Scene { .. };
    let clip = kgpui::Rect { 5, 0, 10, 20 };
    assert(ready && layout.underline_marked_text(display, editor.marked_text_range(), scene, kgpui::Point { .. }, clip, kgpui::gray(0)));
    assert(scene.commands.len == 1 && scene.commands[0].rect.w == 10 && scene.commands[0].rect.y == 19);
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { focus: 17, .. };
    var pointer = desktop::Pointer { .. };
    var actions: i64[>..<]                = [];
    var routes:  desktop::EditRoute[>..<] = [];
    let blurred = desktop::route_with_edits(tree, state, pointer, actions, [], [], false, routes);
    assert(blurred && routes.len == 1 && routes[0].blur == 17 && state.focus == 0);
    print("Desktop text batches, focus loss, undo and marked decoration passed");
}

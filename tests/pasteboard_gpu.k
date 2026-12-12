import kgpui from "..";
import kgpui.desktop;
import kgpui.macos;
import gfx;
import std;

fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Clipboard", 180, 90, true));
    defer host.close(images);
    var board = macos::Pasteboard { .. };
    assert(board.open(macos::BoardKind.Private));
    defer board.close();
    var item = kgpui::ClipboardItem { .. };
    assert(item.add_entry(kgpui::ClipboardKind.Text, "你好\nK", "{}", "<b>你好</b>"));
    assert(board.write_item(item));
    var editor = kgpui::Editor { .. };
    assert(editor.load_text("old") && editor.select_range(0, 3));
    let batch = [
        gfx::Event { kind: gfx::EVENT_KEY, scancode: gfx::scancode("V") as i32, mods: gfx::MOD_GUI, down: true, .. },
        gfx::Event { kind: gfx::EVENT_KEY, scancode: gfx::scancode("A") as i32, mods: gfx::MOD_GUI, down: true, .. },
        gfx::Event { kind: gfx::EVENT_KEY, scancode: gfx::scancode("X") as i32, mods: gfx::MOD_GUI, down: true, .. },
    ];
    let changed = desktop::edit_with_clipboard(editor, batch, true) { write, bytes => board.exchange_clipboard(write, bytes) };
    assert(changed && editor.text.len == 0 && editor.undo() && editor.text == "你好K");
    assert(board.read_item(item) && item.bytes == "你好K");
    assert(editor.undo() && editor.text == "old");
    print("Desktop keyboard batch with an AppKit clipboard passed");
}

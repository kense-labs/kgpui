import kgpui from "..";
import std;

fn main() {
    var editor = kgpui::Editor { .. };
    let original = "中👩‍💻é🇨🇳ab";
    assert(editor.load_text(original));
    let count = editor.boundaries.len;
    var selections = 0;
    for a in count {
        for b in count {
            for success in [false, true] {
                assert(editor.load_text(original) && editor.select_range(a, b));
                let revision = editor.revision;
                let lo = editor.boundaries[min(a, b)];
                let hi = editor.boundaries[max(a, b)];
                var calls = 0;
                let cut = editor.clipboard_action(kgpui::ClipboardAction.Cut, false) { write, bytes =>
                    calls++;
                    assert(write && bytes == original[lo..hi]);
                    success
                };
                assert(cut == (a != b && success));
                assert(calls == (if a == b { 0 } else { 1 }));
                if cut {
                    assert(editor.text == str(original[..lo], original[hi..]));
                    assert(editor.undo());
                } else {
                    assert(editor.revision == revision && editor.history.len == 0);
                }
                assert(editor.text == original && editor.selection.anchor == a && editor.selection.cursor == b);
                selections++;
            }
        }
    }
    assert(editor.load_text("a\0b") && editor.select_range(0, 3));
    let bad = editor.clipboard_action(kgpui::ClipboardAction.Cut, false) { write, bytes => assert(false); true };
    assert(!bad && editor.text == "a\0b");
    assert(editor.load_text("safe") && editor.select_range(4, 1));
    let denied = editor.clipboard_action(kgpui::ClipboardAction.Paste, false) { write, bytes =>
        assert(!write);
        bytes.append("discarded");
        false
    };
    let invalid = [255 as u8];
    assert(!denied && !editor.paste_text(invalid) && !editor.paste_text("") && !editor.paste_text("\r\n", true));
    assert(editor.text == "safe" && editor.history.len == 0 && editor.select_range(4, 1) && editor.compose("x"));
    let refused = editor.clipboard_action(kgpui::ClipboardAction.Copy, false) { write, bytes => assert(false); true };
    assert(!refused && editor.composing && editor.text == "safe");
    var item = kgpui::ClipboardItem { .. };
    var value: u8[>..] = [];
    assert(item.add_entry(kgpui::ClipboardKind.Path, "/first"));
    assert(item.add_entry(kgpui::ClipboardKind.Path, "/second"));
    assert(item.clipboard_string(value) && value == "/first/second");
    assert(item.add_entry(kgpui::ClipboardKind.Png, invalid));
    assert(item.add_entry(kgpui::ClipboardKind.Text, "abc", "json"));
    assert(item.add_entry(kgpui::ClipboardKind.Text, "汉字"));
    assert(item.clipboard_string(value) && value == "abc汉字" && !item.clipboard_metadata(value));
    assert(editor.load_text("") && editor.paste_item(item) && editor.text == "abc汉字" && editor.undo());
    item.reset_clipboard();
    assert(!item.add_entry(kgpui::ClipboardKind.Path, "a\0b") && !item.add_entry(kgpui::ClipboardKind.Text, invalid));
    assert(item.add_entry(kgpui::ClipboardKind.Text, "", "", "", true));
    assert(item.clipboard_metadata(value) && value.len == 0 && !item.clipboard_string(value));
    for i in 1..kgpui::MAX_CLIPBOARD_ENTRIES { assert(item.add_entry(kgpui::ClipboardKind.Text, "t")); }
    assert(!item.add_entry(kgpui::ClipboardKind.Text, "over") && item.bytes.len == kgpui::MAX_CLIPBOARD_ENTRIES - 1);
    item.entries[0].end = -1;
    assert(!item.valid_item() && !item.clipboard_string(value));
    print(selections, " clipboard selection and acknowledgement cases passed");
}

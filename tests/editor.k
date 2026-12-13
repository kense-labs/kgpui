import kgpui from "..";
fn main() {
    var e = kgpui::Editor { .. };
    assert(e.load_text("你好👩‍💻é🇨🇳"));
    assert(e.boundaries.len == 6);
    assert(e.select_range(3, 3));
    assert(e.erase(true) && e.text == "你好é🇨🇳");
    assert(e.undo() && e.text == "你好👩‍💻é🇨🇳");
    assert(e.redo() && e.erase(false) && e.text == "你好🇨🇳");
    assert(e.select_range(2, 0));
    assert(e.compose("zhong"));
    assert(!e.undo() && !e.erase(true) && !e.select_range(0, 0));
    assert(e.compose("中国") && e.text == "你好🇨🇳");
    assert(e.commit_composition("中国") && e.text == "中国🇨🇳");
    assert(e.undo() && e.selection.cursor == 0 && e.selection.anchor == 2);
    assert(e.insert_text("K") && !e.redo() && e.text == "K🇨🇳");
    assert(e.insert_text("́") && e.selection.cursor == 1);
    assert(e.undo() && e.text == "K🇨🇳");
    assert(e.redo() && e.text == "Ḱ🇨🇳");
    e.move_cursor(true, true);
    assert(e.erase(true) && e.text == "Ḱ");
    assert(e.compose("draft"));
    e.cancel_composition();
    assert(!e.insert_text("\x80") && e.text == "Ḱ");
    assert(e.load_text("a\r\nb") && e.boundaries.len == 4);
    assert(!e.undo() && !e.erase(true));
    differential();
    incremental_and_bounded();
    print("Editor tests passed");
}

fn incremental_and_bounded() {
    // Large mixed ASCII + emoji + combining-mark document edited at front/middle/end.
    var doc: u8[>..] = [];
    for i in 200 { doc.append("hello world "); }
    doc.append("👩‍💻é🇨🇳");
    for i in 200 { doc.append(" tail_text"); }
    var e = kgpui::Editor { .. };
    assert(e.load_text(doc));
    assert(e.select_range(0, 0) && e.insert_text("PREFIX_"));
    compare(e);
    assert(e.select_range(20, 25) && e.insert_text("🚀"));
    compare(e);
    assert(e.undo());
    compare(e);
    assert(e.redo());
    compare(e);
    // replace_utf16 fast-path (unchanged text keeps history untouched) and single-pass update.
    let before_steps = e.history.len;
    assert(e.replace_utf16(e.text, 0, 6) && e.history.len == before_steps && e.selection.anchor == 0 && e.selection.cursor == 6);
    assert(e.replace_utf16("a😀b", 1, 3) && e.text == "a😀b" && e.selection.anchor == 1 && e.selection.cursor == 2);
    compare(e);
    assert(e.undo());
    compare(e);
    // Bounded undo history caps steps cleanly while keeping recent undo/redo consistent.
    var capped = kgpui::Editor { .. };
    assert(capped.load_text(""));
    for i in 4200 { assert(capped.insert_text("x")); }
    assert(capped.history.len <= 4096 && capped.text.len == 4200);
    assert(capped.undo() && capped.text.len == 4199 && capped.redo() && capped.text.len == 4200);
}

fn compare(e: kgpui::Editor&) {
    var reference = kgpui::Editor { .. };
    assert(reference.load_text(e.text));
    assert(e.boundaries == reference.boundaries && e.units == reference.units);
    assert(e.selection.cursor < e.boundaries.len);
    for i in e.units.len {
        let offset = e.utf16_offset(i);
        assert(e.grapheme_offset(offset, true) == i && e.grapheme_offset(offset, false) == i);
        if i > 0 && offset - e.units[i - 1] > 1 {
            assert(e.grapheme_offset(offset - 1, true) == i && e.grapheme_offset(offset - 1, false) == i - 1);
        }
    }
}
fn differential() {
    var e = kgpui::Editor { .. };
    assert(e.load_text("🇨🇳👩💻\r\nक्ष"));
    for i in 500 {
        let left = (i * 23 + 2) % e.boundaries.len;
        var right = left;
        if i % 4 == 3 { right = e.boundaries.len - 1; }
        assert(e.select_range(right, left));
        if i % 6 == 0 { assert(e.insert_text("‍")); }
        else if i % 6 == 1 { assert(e.insert_text("🇺")); }
        else if i % 6 == 2 { assert(e.insert_text("́")); }
        else if i % 6 == 3 { assert(e.insert_text("👩💻")); }
        else if i % 6 == 4 { assert(e.insert_text("\r")); }
        else { assert(e.insert_text("\n")); }
        compare(e);
        assert(e.undo());
        compare(e);
        assert(e.redo());
        compare(e);
    }
}

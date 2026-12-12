import kgpui from "..";
import std;
fn main() {
    nested_ranges();
    var e = kgpui::Editor { .. };
    var display = kgpui::Editor { .. };
    assert(e.load_text("A👩‍💻BCD") && e.select_range(3, 1));
    let rev = e.revision;
    let original = e.selected_text_range();
    assert(original.anchor == 7 && original.cursor == 1);
    assert(e.replace_and_mark("拼yin", kgpui::Utf16Range { 4, 1 }));
    assert(e.text == "A👩‍💻BCD" && e.position == 0 && e.revision == rev);
    assert(e.marked_text_range().anchor == 1 && e.marked_text_range().cursor == 5);
    assert(e.selected_text_range().anchor == 5 && e.selected_text_range().cursor == 2);
    assert(e.preview(display) && display.text == "A拼yinCD" && display.history.len == 0);
    assert(!e.replace_and_mark("x", kgpui::Utf16Range { 0, 2 }));
    assert(!e.replace_and_mark("\xff") && !e.set_selected_text_range(kgpui::Utf16Range { 3, 10 }));
    assert(e.preview(display) && display.text == "A拼yinCD");
    assert(e.replace_and_mark("音", kgpui::Utf16Range { 0, 1 }, kgpui::Utf16Range { 2, 5 }));
    assert(e.preview(display) && display.text == "A拼音CD" && display.selection.anchor == 2);
    var slice: u8[>..<] = [];
    let adjusted = e.text_for_range(kgpui::Utf16Range { 1, 3 }, slice);
    assert(adjusted.cursor == 3 && slice == "拼音");
    assert(e.commit_composition("音") && e.text == "A拼音CD" && e.position == 1 && e.selection.cursor == 3);
    assert(e.undo() && e.text == "A👩‍💻BCD" && e.selection.anchor == 3 && e.selection.cursor == 1);
    assert(e.redo() && e.text == "A拼音CD" && e.selection.cursor == 3);
    assert(e.compose("a") && e.replace_and_mark("hello", kgpui::Utf16Range { 2, 2 }, kgpui::Utf16Range { 0, 5 }));
    assert(e.preview(display) && display.text == "helloD");
    e.cancel_composition();
    assert(e.text == "A拼音CD" && e.position == 1 && e.marked_text_range().absent());
    assert(e.load_text("A👩‍💻éZ"));
    let expanded = e.text_for_range(kgpui::Utf16Range { 2, 7 }, slice);
    assert(expanded.anchor == 1 && expanded.cursor == 8 && slice == "👩‍💻é");
    assert(e.replace_text_in_range("词", kgpui::Utf16Range { 7, 2 }) && e.text == "A词Z");
    assert(e.undo() && e.select_range(1, 1));
    assert(e.compose("́") && e.preview(display) && display.text == "Á👩‍💻éZ");
    assert(e.commit_composition("̀") && e.text == "À👩‍💻éZ" && e.undo());
    assert(e.replace_and_mark("xy", kgpui::Utf16Range { 1, 1 }));
    assert(e.unmark_text() && e.selection.cursor == 2 && e.undo() && e.redo() && e.selection.cursor == 2);
    assert(e.load_text("Z") && e.compose_scalars("👩‍💻中文", 3, 1));
    assert(e.marked_selection.anchor == 5 && e.marked_selection.cursor == 6);
    assert(e.preview(display) && display.selection.anchor == 1 && display.selection.cursor == 2);
    assert(!e.compose_scalars("a", 2, 1) && e.marked_selection.anchor == 5);
    assert(e.set_selected_text_range(kgpui::Utf16Range { 7, 5 }) && e.unmark_text());
    assert(e.selection.anchor == 3 && e.selection.cursor == 1 && e.text == "👩‍💻中文Z");
    assert(e.load_text("") && e.replace_and_mark("😀", kgpui::Utf16Range { 1, 1 }));
    assert(e.selected_text_range().cursor == 0 && e.selected_text_range().anchor == 0);
    e.cancel_composition();
    geometry();
    print("UTF-16 marked ranges, nested updates, undo and candidate geometry passed");
}
fn geometry() {
    var e = kgpui::Editor { .. };
    var t = kgpui::TextLayout { .. };
    let origin = kgpui::Point { 5, 8 };
    var boxes: kgpui::Rect[>..<] = [];
    assert(e.load_text("a👩‍💻\ncd"));
    let ready = t.typeset(e, 60, 16) { cluster => 10.0 };
    assert(ready && t.selection_bounds_for_range(e, kgpui::Utf16Range { 2, 8 }, origin, boxes));
    assert(boxes.len == 2 && boxes[0].x == 15 && boxes[0].w == 10 && boxes[1].x == 5 && boxes[1].y == 24);
    assert(t.character_index_for_point(e, kgpui::Point { 19, 10 }, origin) == 1);
    let caret, ok = t.bounds_for_range(e, kgpui::Utf16Range { 6, 6 }, origin);
    assert(ok && caret.x == 25 && caret.y == 8);
    assert(e.load_text("AאבB") && t.character_index_for_point(e, origin, origin) == -1);
    let edges = [0 as f32, 10, 30, 20, 20, 10, 30, 40];
    assert(t.shape_line(e, edges, 20));
    assert(t.selection_bounds_for_range(e, kgpui::Utf16Range { 0, 3 }, origin, boxes));
    assert(boxes.len == 2 && boxes[0].w == 10 && boxes[1].x == 15 && boxes[1].w == 20);
}

// Compare a replacement in the provisional document to a direct byte splice.
// Include empty, disjoint, enclosing and partially overlapping intervals.
fn nested_ranges() {
    let original = "ABCDE";
    var count = 0;
    for left in 6 {
        for right in left..6 {
            for patch in ["", "x", "xyz"] {
                let visible = str(original[..left], patch, original[right..]);
                for a in 0..visible.len + 1 {
                    for b in a..visible.len + 1 {
                        var e = kgpui::Editor { .. };
                        assert(e.load_text(original) && e.select_range(right, left));
                        assert(e.compose(patch));
                        assert(e.replace_and_mark("Q", kgpui::Utf16Range { 0, 1 }, kgpui::Utf16Range { a, b }));
                        var display = kgpui::Editor { .. };
                        assert(e.preview(display) && display.text == str(visible[..a], "Q", visible[b..]));
                        assert(e.text == original && e.history.len == 0);
                        assert(e.commit_composition("中文") && e.text == str(visible[..a], "中文", visible[b..]));
                        assert(e.position == 1 && e.undo() && e.text == original && e.selection.anchor == right);
                        assert(e.redo() && e.selection.cursor == a + 2);
                        count++;
                    }
                }
            }
        }
    }
    print(count, " nested replacement intervals passed");
}

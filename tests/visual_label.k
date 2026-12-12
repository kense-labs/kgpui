import kgpui from "..";
import std;
fn main() {
    let primary, ok = kgpui::truetype(embed_file("shaping.ttf"));
    let hebrew, valid = kgpui::truetype(embed_file("hebrew.ttf"));
    assert(ok && valid);
    let faces = [primary, hebrew];
    var layout = kgpui::LabelLayout { .. };
    assert(layout.layout_label(faces, "אבג", 20));
    assert(layout.width == 30 && layout.glyphs.len == 3 && layout.stops.len == 4);
    for i in 3 {
        assert(layout.glyphs[i].start == 4 - 2 * i && layout.glyphs[i].end == 6 - 2 * i);
        assert(layout.glyphs[i].x == 10 * i && layout.glyphs[i].face == 1);
    }
    for i in 4 { assert(layout.label_hit(10 * i) == 6 - 2 * i); }
    assert(layout.layout_label(faces, "AOאבA", 20));
    assert(layout.glyphs.len == 4 && layout.glyphs[0].id == 4 && layout.glyphs[0].end == 2);
    assert(layout.glyphs[1].start == 4 && layout.glyphs[2].start == 2 && layout.glyphs[3].start == 6);
    assert(layout.label_hit(10) == 1 && layout.label_hit(30) == 4);
    assert(layout.label_hit(20, true) == 2 && layout.label_hit(20) == 6);
    assert(layout.label_caret(2, true) == 20 && layout.label_caret(2) == 40);
    assert(layout.layout_label(faces, "אב12ג", 20));
    let offsets = [6, 4, 5, 2, 0];
    for i in offsets.len { assert(layout.glyphs[i].start == offsets[i]); }
    assert(layout.layout_label(faces, "(אב)", 20));
    assert(layout.glyphs[0].id == 3 && layout.glyphs[0].start == 5 && layout.glyphs[3].id == 2);
    assert(layout.layout_label(faces, "A⁧אב⁩B", 20));
    assert(layout.glyphs.len == 4 && layout.glyphs[1].start == 6 && layout.glyphs[3].start == 11);
    assert(layout.layout_label(faces, "אְּב", 20));
    assert(layout.stops.len == 3 && layout.glyphs.len == 3 && layout.width == 20);
    let base = layout.glyphs[1];
    let mark = layout.glyphs[2];
    assert(base.id == 4 && base.start == 0 && base.end == 6 && mark.id == 5 && mark.start == 0 && mark.end == 6);
    assert(mark.x == 14 && mark.y == -8 && layout.label_hit(10) == 6);
    assert(layout.layout_label(faces, "אְבג", 20, 20));
    assert(layout.visible == 4 && layout.truncated && layout.glyphs[0].start == 4 && layout.glyphs[0].end == 8);
    assert(layout.label_hit(0) == 4 && layout.label_hit(20) == 0);
    assert(!layout.layout_label(faces, "אבג", 20, 9) && layout.visible == 4);
    assert(layout.layout_label(faces, "אבג", 20, 10) && layout.visible == 0 && layout.stops.len == 1);
    assert(layout.layout_label(faces, "", 20, -1, kgpui::Direction.Rtl));
    assert(layout.stops.len == 1 && layout.glyphs.len == 0);
    for i in hebrew.substitutions.len {
        var partial = hebrew;
        partial.substitutions = hebrew.substitutions[..i];
        if layout.layout_label([partial], "אְּב", 20) { assert(layout.width == 20); }
    }
    print("Visual Hebrew, mixed-direction ligatures, fallback, isolates, mirrored pairs, marks, carets and ellipsis passed");
}

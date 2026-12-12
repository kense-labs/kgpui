import kgpui from "..";
import std;
fn main() {
    let primary, ok = kgpui::truetype(embed_file("shaping.ttf"));
    let other, valid = kgpui::truetype(embed_file("fallback.ttf"));
    assert(ok && valid && other.glyph_id(193) == 0);
    let faces = [primary, other];
    var layout = kgpui::LabelLayout { .. };
    var reference = kgpui::LabelLayout { .. };
    assert(layout.layout_label(faces, "ÁA", 20));
    assert(reference.layout_label(faces, "ÁA", 20));
    assert(layout.glyphs.len == 3 && layout.width == reference.width);
    for i in 3 {
        let g = layout.glyphs[i];
        let r = reference.glyphs[i];
        assert(g.face == r.face && g.id == r.id && g.x == r.x && g.y == r.y && g.advance == r.advance);
        if i < 2 { assert(g.face == 1 && g.start == 0 && g.end == 2); }
    }
    assert(layout.stops.len == 3 && layout.label_hit(10) == 2 && reference.label_hit(10) == 3);
    assert(layout.layout_label(faces, "ÁAAA", 20, 20) && layout.truncated && layout.visible == 2);
    assert(layout.label_hit(20) == 2 && layout.glyphs[2].start == 2);
    var run = kgpui::GlyphRun { .. };
    assert(other.shape_latin("ÁÁ", run) && run.glyphs.len == 4);
    assert(run.glyphs[2].start == 2 && run.glyphs[3].end == 5);
    assert(layout.layout_label(faces, "ÁA", 20));
    layout.glyphs[1].advance = 5;
    layout.width += 5;
    layout.stops.clear();
    layout.label_stops([0, 2, 3]);
    assert(layout.stops[1].x == 15);
    print("Canonical fallback, positioning, caret and ellipsis byte ranges passed");
}

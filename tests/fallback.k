import kgpui from "..";
import std;
fn main() {
    let primary, ok = kgpui::truetype(embed_file("shaping.ttf"));
    let other, valid = kgpui::truetype(embed_file("fallback.ttf"));
    assert(ok && valid);
    let faces = [primary, other];
    var layout = kgpui::LabelLayout { .. };
    assert(layout.layout_label(faces, "AO中𐀀AA", 20));
    assert(layout.width == 78 && layout.ascent == 18 && layout.descent == -6);
    assert(layout.glyphs.len == 5 && layout.stops.len == 7);
    let ligature = layout.glyphs[0];
    assert(ligature.face == 0 && ligature.id == 4 && ligature.start == 0 && ligature.end == 2);
    let positions = [0, 10, 20, 30, 40, 58, 78];
    let boundaries = [0, 1, 2, 5, 9, 10, 11];
    for i in positions.len {
        assert(layout.stops[i].x == positions[i] && layout.stops[i].offset == boundaries[i]);
        assert(layout.label_hit(positions[i]) == boundaries[i]);
    }
    assert(layout.glyphs[1].face == 1 && layout.glyphs[2].face == 1 && layout.glyphs[3].face == 0);
    assert(layout.label_hit(-10) == 0 && layout.label_hit(300) == 11);
    assert(layout.layout_label(faces, "Á́A", 20));
    assert(layout.glyphs[1].x == 3 && layout.glyphs[1].y == -8);
    assert(layout.glyphs[2].x > 3.1999 && layout.glyphs[2].x < 3.2001 && layout.glyphs[2].y == -10.5);
    assert(layout.label_hit(10) == 5);
    // The primary face has the base letter but lacks the combining acute.
    assert(layout.layout_label(faces, "ÁA", 20));
    assert(layout.glyphs[0].face == 1 && layout.glyphs[1].face == 1 && layout.glyphs[2].face == 0);
    assert(layout.stops.len == 3 && layout.label_hit(10) == 3 && layout.width == 30);
    assert(layout.layout_label(faces, "ÁAAA", 20, 20));
    assert(layout.visible == 3 && layout.truncated && layout.width == 20 && layout.stops.len == 2);
    assert(layout.glyphs[2].start == 3 && layout.glyphs[2].end == 6 && layout.label_hit(20) == 3);
    assert(!layout.layout_label(faces, "ÁAAA", 20, 9));
    assert(!layout.layout_label(faces, "AΩ", 20));
    assert(!layout.layout_label(faces[..0], "A", 20));
    assert(layout.visible == 3 && layout.truncated && layout.width == 20);
    assert(layout.layout_label(faces, "AAA", 20, 10) && layout.visible == 0 && layout.stops.len == 1);
    assert(layout.layout_label(faces, "AAA", 20, 56) && !layout.truncated && layout.width == 56);
    assert(layout.layout_label(faces, "", 20) && layout.glyphs.len == 0 && layout.stops.len == 1);
    for width in 10..91 {
        assert(layout.layout_label(faces, "Á中AA中", 20, width));
        assert(layout.width <= width);
        let cuts = [0, 3, 6, 7, 8, 11];
        let required = [10, 20, 30, 50, 68, 68];
        var expected = 0;
        for i in cuts.len { if required[i] <= width { expected = cuts[i]; } }
        assert(layout.visible == expected);
        assert(layout.stops[layout.stops.len - 1].offset == expected);
    }
    for i in other.positions.len {
        var short = other;
        short.positions = other.positions[..i];
        var run = kgpui::GlyphRun { .. };
        let shaped = short.shape_latin("Á́", run);
        if shaped { assert(run.glyphs.len == 3); }
    }
    for i in other.definitions.len {
        var short = other;
        short.definitions = other.definitions[..i];
        var run = kgpui::GlyphRun { .. };
        let shaped = short.shape_latin("Á́", run);
        if shaped { assert(run.glyphs.len == 3); }
    }
    print("Fallback, UTF-8 clusters, ligature stops and truncation passed");
}

import kgpui from "..";
import std;
// Exercise the same 36 syllable shapes as the bounded model.
fn bounded(face: kgpui::TrueTypeFace, gaps: i64, reph: bool, left: bool, marks: i64) {
    var run = kgpui::GlyphRun { .. };
    let halant = face.glyph_id(0x94d);
    if reph { run.glyphs.push(kgpui::PositionedGlyph { id: 11, end: 30, form: kgpui::DEV_REPH, .. }); }
    for i in gaps {
        run.glyphs.push(kgpui::PositionedGlyph { id: 4 + i, end: 30, form: kgpui::DEV_BASE, .. });
        run.glyphs.push(kgpui::PositionedGlyph { id: halant, end: 30, .. });
    }
    run.glyphs.push(kgpui::PositionedGlyph { id: 3, end: 30, form: kgpui::DEV_BASE, .. });
    if left { run.glyphs.push(kgpui::PositionedGlyph { id: 9, end: 30, form: kgpui::DEV_LEFT, .. }); }
    for i in marks { run.glyphs.push(kgpui::PositionedGlyph { id: 12 + i, end: 30, form: kgpui::DEV_MODIFIER, .. }); }
    let count = run.glyphs.len;
    face.dev_reorder(run);
    assert(run.glyphs.len == count);
    var expected: i64[>..<] = [];
    if gaps >= 1 {
        expected.push(4);
        expected.push(7);
        if reph { expected.push(11); }
    }
    if gaps == 2 { expected.push(5); expected.push(7); }
    if left { expected.push(9); }
    expected.push(3);
    if reph && gaps == 0 { expected.push(11); }
    for i in marks { expected.push(12 + i); }
    assert(expected.len == count);
    for i in count { assert(run.glyphs[i].id == expected[i]); }
}
fn main() {
    let face, ok = kgpui::truetype(embed_file("devanagari.ttf"));
    assert(ok && face.glyph_id(0x94d) == 7);
    for gaps in 3 {
        for mask in 4 {
            for marks in 3 { bounded(face, gaps, (mask & 1) != 0, (mask & 2) != 0, marks); }
        }
    }
    var run = kgpui::GlyphRun { .. };
    assert(face.shape_script("", run, "dev2") && run.glyphs.len == 0);
    assert(face.shape_script("क्र", run, "dev2") && run.glyphs.len == 1 && run.glyphs[0].id == 12);
    assert(face.shape_script("क्र्", run, "dev2") && run.glyphs.len == 2 && run.glyphs[1].id == 7);
    assert(face.shape_script("र्कि", run, "dev2") && run.glyphs.len == 3);
    assert(run.glyphs[0].id == 14 && run.glyphs[1].id == 3 && run.glyphs[2].id == 11);
    for g in run.glyphs { assert(g.start == 0 && g.end == 12); }
    assert(run.glyphs[2].dx == -300 && run.glyphs[2].dy == 200);
    assert(face.shape_script("र्कं", run, "dev2") && run.glyphs[1].id == 11 && run.glyphs[2].id == 6);
    assert(face.shape_script("क्", run, "dev2") && run.glyphs.len == 2);
    assert(run.glyphs[1].id == 7 && run.glyphs[1].dx == -700 && run.glyphs[1].dy == -120);
    assert(face.shape_script("क्ग", run, "dev2") && run.width == 1880);
    assert(run.glyphs[0].id == 13 && run.glyphs[0].end == 6 && run.glyphs[1].start == 6);
    assert(face.shape_script("क्गि", run, "dev2") && run.width == 2880);
    for g in run.glyphs { assert(g.start == 0 && g.end == 12); }
    assert(face.shape_script("क्‍ग", run, "dev2") && run.glyphs[0].id == 13);
    assert(face.shape_script("क्‌ग", run, "dev2") && run.glyphs[0].id == 3 && run.glyphs[1].id == 7);
    assert(face.shape_script("र्ग्कि", run, "dev2") && run.glyphs.len == 5);
    assert(run.glyphs[2].id == 11 && run.glyphs[2].end == 12 && run.glyphs[3].start == 12);
    var layout = kgpui::LabelLayout { .. };
    var plain = face;
    plain.substitutions = plain.substitutions[..0];
    assert(layout.layout_label([plain, face], "कि", 20) && layout.glyphs[0].face == 1);
    assert(layout.layout_label([face], "Aक्षिA", 20) && layout.glyphs[1].id == 14);
    assert(layout.layout_label([face], "אक्षि", 20) && layout.glyphs[0].id == 14);
    let latin, valid = kgpui::truetype(embed_file("shaping.ttf"));
    assert(valid && layout.layout_label([latin, face], "Aक्षिA", 20));
    assert(layout.stops.len == 4 && layout.glyphs.len == 4 && layout.label_hit(40) == 13);
    assert(layout.glyphs[1].face == 1 && layout.glyphs[1].id == 14 && layout.glyphs[2].id == 10);
    assert(layout.layout_label([face], "क्षिक्ग", 20, 30));
    assert(layout.truncated && layout.visible == 12 && layout.label_hit(29) == 12);
    assert(!layout.layout_label([face], "ख", 20) && layout.visible == 12);
    print("Devanagari conjuncts, reph, halant, join controls, marks, spacing and UTF-8 carets passed");
}

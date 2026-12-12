import kgpui from "..";
import std;

fn main() {
    let face, ok = kgpui::truetype(embed_file("cursive.ttf"));
    assert(ok);
    var label = kgpui::LabelLayout { .. };
    // HarfBuzz reference positions in design units, including a skipped
    // vowel attached to the first letter after the baseline shift.
    assert(label.layout_label([face], "بَبب", face.units));
    assert(label.width == 2700 && label.glyphs.len == 4);
    assert(label.glyphs[0].x == 0 && label.glyphs[0].y == 0 && label.glyphs[0].advance == 950);
    assert(label.glyphs[1].x == 1000 && label.glyphs[1].y == 70 && label.glyphs[1].advance == 850);
    assert(label.glyphs[2].x == 1700 && label.glyphs[2].y == 220 && label.glyphs[2].advance == 900);
    assert(label.glyphs[3].x == 1900 && label.glyphs[3].y == -380 && label.glyphs[3].start == 2);
    assert(label.label_hit(950) == 6 && label.label_hit(1800) == 4);
    // ExtensionPos with a forward baseline and RTL advances.
    assert(label.layout_label([face], "للل", face.units));
    assert(label.width == 2700 && label.glyphs.len == 3);
    assert(label.glyphs[0].y == -220 && label.glyphs[1].y == -150 && label.glyphs[2].y == 0);
    assert(label.layout_label([face], "بب بب", face.units));
    assert(label.glyphs[0].y == 0 && label.glyphs[1].y == 120);
    assert(label.glyphs[3].y == 0 && label.glyphs[4].y == 120);
    assert(label.layout_label([face], "ABO", face.units));
    assert(label.width == 2600 && label.glyphs[0].advance == 850);
    assert(label.glyphs[1].x == 750 && label.glyphs[1].y == -120);
    assert(label.glyphs[2].x == 1600 && label.glyphs[2].y == -260);
    assert(label.layout_label([face], "OBA", face.units));
    assert(label.width == 3061 && label.glyphs[1].advance == 1061 && label.glyphs[2].x == 2061);
    assert(label.layout_label([face], "بَّ", face.units));
    assert(label.glyphs[1].id == 18 && label.glyphs[2].start == 2 && label.glyphs[1].end == 6);
    assert(label.glyphs[2].x == 10 && label.glyphs[2].y == -180);
    assert(label.layout_label([face], "بَّ", face.units));
    assert(label.glyphs[2].start == 4 && label.glyphs[2].x == 10 && label.glyphs[2].y == -180);
    var run = kgpui::GlyphRun { .. };
    for n in face.positions.len {
        var partial = face;
        partial.positions = face.positions[..n];
        if partial.shape_script("ببب", run, "arab") {
            assert(run.glyphs.len == 3 && run.width >= 2700 && run.width <= 3000);
        }
        if partial.shape_script("للل", run, "arab") { assert(run.glyphs.len == 3); }
    }
    print("Cursive chains, marks, extension lookups, direction, hit testing and truncated GPOS passed");
}

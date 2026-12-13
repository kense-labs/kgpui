import kgpui from "..";
import std;
fn main() {
    let face, ok = kgpui::truetype(embed_file("arabic.ttf"));
    assert(ok);
    let faces = [face];
    var forms: i64[>..<] = [];
    assert(kgpui::arabic_forms("بَباب", forms));
    assert(forms[0] == kgpui::FORM_INIT && forms[2] == 0 && forms[4] == kgpui::FORM_MEDI);
    assert(forms[6] == kgpui::FORM_FINA && forms[8] == kgpui::FORM_ISOL);
    assert(kgpui::joining_type(0x200c) == 0 && kgpui::joining_type(0x200d) == 7);
    assert(kgpui::joining_type(0x064e) == 8 && kgpui::joining_type(0x10ffff) == 0);
    var label = kgpui::LabelLayout { .. };
    assert(label.layout_label(faces, "ببب", 20));
    assert(label.glyphs[0].id == 7 && label.glyphs[1].id == 9 && label.glyphs[2].id == 8);
    assert(label.width == 30 && label.label_hit(10) == 4 && label.label_hit(20) == 2);
    assert(label.layout_label(faces, "ب‌ب", 20));
    assert(label.glyphs.len == 2 && label.glyphs[0].id == 3 && label.glyphs[1].id == 3);
    assert(label.glyphs[0].start == 5 && label.label_hit(10) == 5);
    assert(label.layout_label(faces, "ب‍ب", 20));
    assert(label.glyphs.len == 2 && label.glyphs[0].id == 7 && label.glyphs[1].id == 8);
    assert(label.layout_label(faces, "بـب", 20));
    assert(label.glyphs[0].id == 7 && label.glyphs[1].id == 17 && label.glyphs[2].id == 8);
    // rlig precedes the positional lookups in the fixture's lookup list.
    assert(label.layout_label(faces, "بلا", 20));
    assert(label.glyphs.len == 2 && label.glyphs[0].id == 15 && label.glyphs[0].end == 6);
    assert(label.stops.len == 4 && label.label_hit(5) == 4);
    // MarkLigPos selects different anchors on the two components.
    assert(label.layout_label(faces, "لَاِ", 20));
    assert(label.glyphs.len == 3 && label.glyphs[0].id == 14 && label.width == 10);
    assert(label.glyphs[1].x == 7 && label.glyphs[1].y == -9 && label.glyphs[1].start == 0);
    assert(label.glyphs[2].x == 3 && label.glyphs[2].y == -4 && label.glyphs[2].start == 6);
    // Context skips the vowel. MultipleSubst then splits off a dot.
    assert(label.layout_label(faces, "بَلب", 20));
    assert(label.glyphs.len == 5 && label.glyphs[2].id == 8 && label.glyphs[3].id == 6 && label.glyphs[4].id == 5);
    assert(label.glyphs[2].start == label.glyphs[3].start && label.glyphs[3].x == 22 && label.glyphs[3].y == -6);
    assert(label.layout_label(faces, "أَ", 20) && label.glyphs.len == 2 && label.glyphs[0].end == 6);
    assert(label.layout_label(faces, "أَ", 20) && label.glyphs.len == 2 && label.glyphs[1].start == 0);
    assert(label.layout_label(faces, "ببب", 20, 20));
    assert(label.truncated && label.visible == 2 && label.glyphs[1].id == 3);
    // A cmap-only font must not shadow the next face for joined text.
    var plain = face;
    plain.substitutions = face.substitutions[..0];
    assert(label.layout_label([plain, face], "بب", 20) && label.glyphs[0].face == 1 && label.glyphs[1].face == 1);
    assert(!label.layout_label([plain], "بب", 20) && label.glyphs[0].face == 1);
    // A first face covering only beh still joins through a face change.
    let beh_map = [0 as u8, 12, 0, 0, 0, 0, 0, 28, 0, 0, 0, 0, 0, 0, 0, 1,
                   0, 0, 6, 40, 0, 0, 6, 40, 0, 0, 0, 3];
    var narrow = face;
    narrow.mapping = beh_map;
    assert(label.layout_label([narrow, face], "بل", 20));
    assert(label.glyphs.len == 2 && label.glyphs[0].face == 1 && label.glyphs[0].id == 10);
    assert(label.glyphs[1].face == 0 && label.glyphs[1].id == 8);
    assert(label.layout_label(faces, "AببB", 20));
    assert(label.glyphs.len == 4 && label.glyphs[1].id == 7 && label.glyphs[2].id == 8);
    var run = kgpui::GlyphRun { .. };
    for n in face.substitutions.len {
        var partial = face;
        partial.substitutions = face.substitutions[..n];
        if partial.shape_script("بَلب", run, "arab") {
            for g in run.glyphs { assert(g.start >= 0 && g.end <= 8 && g.id < face.count); }
        }
    }
    for n in face.positions.len {
        var partial = face;
        partial.positions = face.positions[..n];
        if partial.shape_script("لَاِ", run, "arab") { assert(run.width == 1000); }
    }
    assert(kgpui::compose_arabic(0x627, 0x653) == 0x622 && kgpui::compose_arabic(0x627, 0x654) == 0x623);
    assert(kgpui::compose_arabic(0x627, 0x655) == 0x625 && kgpui::compose_arabic(0x648, 0x654) == 0x624);
    assert(kgpui::compose_arabic(0x64a, 0x654) == 0x626 && kgpui::compose_arabic(0x6d5, 0x654) == 0x6c0);
    assert(kgpui::compose_arabic(0x6c1, 0x654) == 0x6c2 && kgpui::compose_arabic(0x6d2, 0x654) == 0x6d3);
    assert(kgpui::compose_arabic(0x628, 0x654) == 0 && kgpui::compose_arabic(0x648, 0x655) == 0);
    print("Arabic forms, join controls, fallback, ligature components, contextual expansion, marks and truncation passed");
}

import kgpui from "..";
import std;

// Walk every requested weight in the expected order of preference.
fn check_weights(want: i64) {
    let top = if want < 400 { want } else if want <= 500 { 500 } else { 1000 };
    var rank = -1;
    for have in want..top + 1 {
        let current = kgpui::weight_rank(want, have);
        assert(current > rank);
        rank = current;
    }
    for distance in 1..want {
        let current = kgpui::weight_rank(want, want - distance);
        assert(current > rank);
        rank = current;
    }
    for have in top + 1..1001 {
        let current = kgpui::weight_rank(want, have);
        assert(current > rank);
        rank = current;
    }
    assert(rank <= 1000);
}
fn main() {
    for weight in 1..1001 { check_weights(weight); }
    let data = embed_file("family.ttc");
    assert(kgpui::font_count(data) == 5 && kgpui::font_count(embed_file("tiny4.ttf")) == 1);
    var faces: kgpui::TrueTypeFace[>..<] = [];
    for i in 5 {
        let face, ok = kgpui::truetype(data, i);
        assert(ok);
        faces.push(face);
    }
    let first, valid = kgpui::truetype(data);
    assert(valid && first.weight == 300 && first.glyph_id(0x10000) == 0);
    assert(faces[1].glyph_id(0x10000) == 4 && faces[2].italic && faces[3].width_class == 4);
    let missing, beyond = kgpui::truetype(data, 5);
    let negative, below = kgpui::truetype(data, -1);
    let single, extra = kgpui::truetype(embed_file("tiny4.ttf"), 1);
    assert(!beyond && !below && !extra);
    var name: u8[>..<] = [];
    assert(first.font_name(name) && name == "Kense 𐀀");
    assert(first.font_name(name, 16, 0x804) && name == "示例字体");
    assert(first.font_name(name, 6) && name == "Demo-0");
    assert(!first.font_name(name, 99) && name == "Demo-0");
    assert(faces[3].font_name(name, 4) && name == "Café");
    var invalid = first;
    let broken: u8[] = [0, 0, 0, 1, 0, 18, 0, 3, 0, 1, 4, 9, 0, 16, 0, 2, 0, 0, 216, 0];
    invalid.names = broken;
    assert(!invalid.font_name(name) && name == "Café");
    assert(kgpui::match_font(faces, "kense 𐀀") == 1);
    assert(kgpui::match_font(faces, "Kense 𐀀", 399) == 0);
    assert(kgpui::match_font(faces, "Kense 𐀀", 700, true) == 2);
    assert(kgpui::match_font(faces, "Kense 𐀀", 700, true, 4) == 3);
    assert(kgpui::match_font(faces, "Demo 2") == 2);
    assert(kgpui::match_font(faces, "示例字体", 400, false, 5, 0x804) == 4);
    assert(kgpui::match_font(faces, "missing") == -1);
    assert(kgpui::match_font(faces, "Arabic", 0) == -1);
    var layout = kgpui::LabelLayout { .. };
    assert(layout.layout_label([faces[1], faces[4]], "𐀀بب", 20));
    assert(layout.glyphs.len == 3 && layout.glyphs[0].face == 0 && layout.glyphs[1].face == 1);
    for n in data.len {
        let partial, accepted = kgpui::truetype(data[..n], 4);
        if accepted { assert(partial.glyph_id(0x628) == 3); }
    }
    var bytes: u8[>..] = [];
    bytes.append(data);
    // Version 2 reserves twelve bytes for the optional digital signature.
    bytes[5] = 2;
    bytes[11] = 2;
    for i in 20..32 { bytes[i] = 0; }
    assert(kgpui::font_count(bytes[..31]) == 0 && kgpui::font_count(bytes) == 2);
    let second, opened = kgpui::truetype(bytes, 1);
    assert(opened && second.weight == 500);
    for i in 12..16 { bytes[i] = 255; }
    let corrupt, accepted = kgpui::truetype(bytes);
    let intact, available = kgpui::truetype(bytes, 1);
    assert(!accepted && available && intact.glyph_id(0x10000) == 4);
    for i in 8..12 { bytes[i] = 255; }
    assert(kgpui::font_count(bytes) == 0);
    print("Font collections, shared tables, UTF-16 names, style selection and fallback passed");
}

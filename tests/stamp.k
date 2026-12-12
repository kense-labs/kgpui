import kgpui from "..";
fn main() {
    let f, ok = kgpui::truetype(embed_file("tiny4.ttf"));
    assert(ok);
    let g = kgpui::LabelGlyph { face: 0, id: 2, .. };
    let a = kgpui::glyph_stamp(g, kgpui::Point { -1.75, 4.5 }, 40, 2);
    let b = kgpui::glyph_stamp(g, kgpui::Point { 2.25, 0.5 }, 40, 2);
    assert(a.x == -1 && a.y == 2 && a.key == b.key && a.key >= 0);
    assert(kgpui::glyph_stamp(g, kgpui::Point { 2.5, 0.5 }, 40, 2).key != a.key);
    assert(kgpui::glyph_stamp(g, kgpui::Point { 2.25, 0.5 }, 41, 2).key != a.key);
    var mask = kgpui::StrokeMask { .. };
    let offset, valid = f.glyph_mask(2, b, 2, 512, mask);
    assert(valid && mask.width == offset.w * 2 && mask.height == offset.h * 2);
    for i in mask.width {
        assert(mask.bits[i] == 0 && mask.bits[mask.bits.len - 1 - i] == 0);
    }
    for i in mask.height {
        assert(mask.bits[i * mask.width] == 0 && mask.bits[(i + 1) * mask.width - 1] == 0);
    }
    let small, fits = f.glyph_mask(2, a, 2, 16, mask);
    assert(!fits && small.w == 0);
}

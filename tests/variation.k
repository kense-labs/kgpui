import kgpui from "..";
import std;

// The geometric CFF2 fixture maps user weight 550 to a normalized 0.25.
// The square grows by 200 units at the maximum. B loses 80 advance units.
// Two axes, one region, one row. The 32-bit delta exercises LONG_WORDS.
fn check_regions() {
    let store: u8[] = [
        0, 1, 0, 0, 0, 12, 0, 1, 0, 0, 0, 28,
        0, 2, 0, 1,
        0, 0, 32, 0, 64, 0,
        192, 0, 224, 0, 0, 0,
        0, 1, 128, 1, 0, 1, 0, 0, 0, 1, 0, 0,
    ];
    let peak:    f32[] = [0.5, -0.5];
    let partial: f32[] = [0.25, -0.75];
    let outside: f32[] = [0.75, 0.25];
    assert(kgpui::item_delta(store, 0, 0, 0, peak) == 65536);
    assert(kgpui::item_delta(store, 0, 0, 0, partial) == 16384);
    assert(kgpui::item_delta(store, 0, 0, 0, outside) == 0);
    for n in store.len { assert(kgpui::item_delta(store[..n], 0, 0, 0, peak) == 0); }
}
fn main() {
    check_regions();
    let data = embed_file("variable.otf");
    let base, ok = kgpui::truetype(data);
    assert(ok && base.axis_count() == 1);
    let axis, found = base.axis_info(0);
    assert(found && axis.tag == "wght" && axis.low == 400 && axis.normal == 400 && axis.high == 700);
    let middle, good = base.font_instance([kgpui::AxisSetting { "wght", 550 }]);
    let heavy, valid = middle.font_instance([kgpui::AxisSetting { "wght", 900 }]);
    assert(good && valid && middle.weight == 550 && heavy.weight == 700);
    assert(middle.variation.coords[0] == 0.25 && heavy.variation.coords[0] == 1);
    assert(middle.ascent == 810 && middle.descent == -205 && heavy.ascent == 840 && heavy.descent == -220);
    assert(base.glyph_advance(2) == 800 && middle.glyph_advance(2) == 850 && middle.glyph_advance(3) == 780);
    assert(heavy.glyph_advance(2) == 1000 && heavy.glyph_advance(3) == 720 && heavy.glyph_advance(6) == 800);
    var layout = kgpui::LabelLayout { .. };
    assert(layout.layout_label([middle], "AB", 1000));
    assert(layout.width == 1630 && layout.label_hit(850) == 1 && layout.glyphs[1].x == 850);
    assert(layout.layout_label([heavy], "AB", 1000));
    assert(layout.width == 1720 && layout.label_hit(1000) == 1 && layout.glyphs[1].x == 1000);
    var path = kgpui::SvgPath { .. };
    let origin = kgpui::Point { .. };
    assert(middle.glyph_path(2, origin, 1000, path) && path.points[1].x == 750);
    assert(heavy.glyph_path(2, origin, 1000, path) && path.points[1].x == 900);
    assert(base.glyph_path(2, origin, 1000, path) && path.points[1].x == 700);
    let reset, restored = heavy.font_instance([]);
    assert(restored && reset.weight == 400 && reset.ascent == 800 && reset.glyph_advance(2) == 800);
    let unknown, accepted = heavy.font_instance([kgpui::AxisSetting { "opsz", 30 }]);
    assert(!accepted && unknown.weight == 700);
    let duplicate, repeated = base.font_instance([kgpui::AxisSetting { "wght", 500 }, kgpui::AxisSetting { "wght", 700 }]);
    assert(!repeated);
    for n in base.variation.mapping.len {
        var broken = base;
        broken.variation.mapping = base.variation.mapping[..n];
        let instance, opened = broken.font_instance([kgpui::AxisSetting { "wght", 550 }]);
        assert(opened == (n == 0));
    }
    for n in heavy.variation.advances.len {
        var clipped = heavy;
        clipped.variation.advances = heavy.variation.advances[..n];
        let width = clipped.glyph_advance(2);
        assert(width == 800 || width == 1000);
    }
    print("Font axes, avar, CFF2 blend, advances, line metrics, caret positions and reset passed");
}

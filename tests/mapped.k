import kgpui from "..";
import std;

// The original quadratic fixture now has two axes. The avar v2 table
// adds half the width coordinate to weight and a quarter weight to width.
// The index map reverses the two rows in the variation store.
fn main() {
    let base, ok = kgpui::truetype(embed_file("mapped.ttf"));
    assert(ok && base.axis_count() == 2);
    let w = kgpui::AxisSetting { "wght", 550 };
    let d = kgpui::AxisSetting { "wdth", 150 };
    let mid, valid = base.font_instance([w, d]);
    let swapped, good = base.font_instance([d, w]);
    assert(valid && good);
    assert(mid.variation.coords[0] == 0.75 && mid.variation.coords[1] == 0.625);
    assert(swapped.variation.coords == mid.variation.coords);
    let full, clamped = base.font_instance([kgpui::AxisSetting { "wght", 700 }, kgpui::AxisSetting { "wdth", 200 }]);
    assert(clamped && full.variation.coords[0] == 1 && full.variation.coords[1] == 1);
    let half, ready = base.font_instance([w]);
    assert(ready && half.variation.coords[0] == 0.5 && half.variation.coords[1] == 0.125);
    var label = kgpui::LabelLayout { .. };
    // HarfBuzz reference positions at the two mapped locations.
    assert(label.layout_label([mid], "AB", 1000));
    assert(label.width == 2770 && label.glyphs[1].x == 870 && label.label_hit(870) == 1);
    assert(label.layout_label([mid], "Á", 1000));
    assert(label.width == 950 && label.glyphs[1].x == 535 && label.glyphs[1].y == -800);
    assert(label.glyphs[1].advance == 0 && label.glyphs[1].start == 1);
    assert(label.layout_label([half], "Á", 1000));
    assert(label.width == 900 && label.glyphs[1].x == 490 && label.glyphs[1].y == -720);
    assert(label.layout_label([half], "C", 1000));
    assert(label.glyphs[0].id == 4 && label.glyphs[0].x == 30 && label.glyphs[0].y == -30);
    // The inclusive alternate condition starts at normalized weight 0.75.
    assert(label.layout_label([mid], "C", 1000));
    assert(label.glyphs[0].id == 2 && label.width == 950);
    assert(label.layout_label([base], "C", 1000));
    assert(label.glyphs[0].id == 4 && label.glyphs[0].x == 10);
    for n in 1..base.variation.mapping.len {
        var broken = base;
        broken.variation.mapping = base.variation.mapping[..n];
        let rejected, opened = broken.font_instance([w, d]);
        assert(!opened);
    }
    var run = kgpui::GlyphRun { .. };
    for n in mid.definitions.len {
        var broken = mid;
        broken.definitions = mid.definitions[..n];
        if broken.shape_latin("AB", run) { assert(run.glyphs.len == 2); }
    }
    for n in mid.substitutions.len {
        var broken = mid;
        broken.substitutions = mid.substitutions[..n];
        if broken.shape_latin("C", run) { assert(run.glyphs.len == 1); }
    }
    assert(kgpui::canonical_pair(65, 0x301) == 0xc1);
    assert(kgpui::canonical_pair(0x1100, 0x1161) == 0xac00);
    assert(kgpui::canonical_pair(0xac00, 0x11a8) == 0xac01);
    assert(kgpui::canonical_pair(0x5d9, 0x5b4) == 0);
    // Horizontal track zero has +20 at 8pt and -10 at 20pt.
    let trak: u8[] = [0, 1, 0, 0, 0, 0, 0, 12, 0, 0, 0, 0,
                      0, 1, 0, 2, 0, 0, 0, 28, 0, 0, 0, 0, 1, 0, 0, 36,
                      0, 8, 0, 0, 0, 20, 0, 0, 0, 20, 255, 246];
    var tracked = mid;
    tracked.tracking = trak;
    assert(tracked.font_tracking() == 10);
    assert(label.layout_label([tracked], "AB", 1000) && label.width == 2790);
    tracked.point_size = 24;
    assert(tracked.font_tracking() == -10);
    tracked.point_size = 6;
    assert(tracked.font_tracking() == 20);
    print("Coupled axes, variable positioning, alternate glyphs, composition and tracking passed");
}

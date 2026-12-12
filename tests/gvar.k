import kgpui from "..";
import std;

// Original geometric font with no HVAR. A has two explicit points per
// tuple, B combines two As and C has one anchor at an intermediate peak.
fn main() {
    // The exact scalar is 3/10. Rounding it to float32 before applying
    // the signed delta incorrectly sends -28.5 to -29 instead of -28.
    let store: u8[] = [0, 1, 0, 0, 0, 12, 0, 1, 0, 0, 0, 22,
                       0, 1, 0, 1, 0, 0, 40, 0, 40, 0,
                       0, 1, 0, 0, 0, 1, 0, 0, 161];
    let coord: f32[] = [0.1875];
    assert(kgpui::item_delta(store, 0, 0, 0, coord) == -28);
    let data = embed_file("quadratic.ttf");
    let base, ok = kgpui::truetype(data);
    assert(ok && base.axis_count() == 1 && base.variation.advances.len == 0);
    let mid, good = base.font_instance([kgpui::AxisSetting { "wght", 550 }]);
    let thin, ready = mid.font_instance([kgpui::AxisSetting { "wght", 100 }]);
    let bold, valid = base.font_instance([kgpui::AxisSetting { "wght", 700 }]);
    assert(good && ready && valid);
    assert(mid.glyph_advance(2) == 900 && mid.glyph_advance(3) == 1800);
    assert(mid.glyph_advance(4) == 900 && mid.glyph_advance(1) == 850);
    assert(base.glyph_advance(2) == 800 && thin.glyph_advance(2) == 700 && bold.glyph_advance(2) == 1000);
    var layout = kgpui::LabelLayout { .. };
    assert(layout.layout_label([mid], "ABC ", 1000));
    assert(layout.width == 4450 && layout.glyphs[2].x == 2700 && layout.label_hit(2700) == 2);
    var path = kgpui::SvgPath { .. };
    let origin = kgpui::Point { .. };
    assert(mid.glyph_path(2, origin, 1000, path) && path.points.len == 6);
    assert(path.points[1].x == 450 && path.points[4].x == 450);
    assert(thin.glyph_path(2, origin, 1000, path) && path.points[1].x == 350);
    assert(mid.glyph_path(3, origin, 1000, path) && path.starts.len == 2);
    assert(path.points[6].x == 1000 && path.points[6].y == -125 && path.points[9].x == 1700);
    assert(mid.glyph_path(4, origin, 1000, path) && path.points[0].x == 195 && path.points[0].y == -120);
    assert(bold.glyph_path(4, origin, 1000, path) && path.points[0].x == 100);
    assert(kgpui::infer_axis(5, 3, 3, 4, 8) == 0 && kgpui::infer_axis(5, 3, 3, 4, 4) == 4);
    assert(kgpui::infer_axis(5, 10, 0, 20, 0) == 10 && kgpui::infer_axis(12, 10, 0, 20, 0) == 20);
    // Shared point numbers may repeat. Both displacements must contribute.
    let packed: u8[] = [3, 2, 0, 2, 0, 2, 1, 6, 253, 130];
    var indices: i64[>..<] = [];
    var p = 0;
    var delta = [kgpui::PointDelta { .. }; 3];
    assert(kgpui::unpack_indices(packed, p, 3, indices));
    assert(kgpui::unpack_axis(packed, p, indices, delta, true));
    assert(kgpui::unpack_axis(packed, p, indices, delta, false));
    assert(delta[2].x == 3 && delta[2].y == 0 && !delta[1].touched);
    for n in mid.variation.glyphs.len {
        var clipped = mid;
        clipped.variation.glyphs = mid.variation.glyphs[..n];
        let before = path.points.len;
        if !clipped.glyph_path(3, origin, 1000, path) { assert(path.points.len == before); }
        let width = clipped.glyph_advance(2);
        assert(width == 800 || width == 900);
    }
    print("TrueType variations, sparse contour inference, component offsets and phantom advances passed");
}

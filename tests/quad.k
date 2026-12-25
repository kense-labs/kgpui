import kgpui from "..";
import std;
import math;

// Metal reference samples use a dashed border, four distinct radii,
// unequal edge widths and translucent stops. Ignore RGB at zero alpha.
fn reference() {
    let first = kgpui::rgba(kgpui::Color { 32, 90, 185 }, 0.72);
    let last = kgpui::rgba(kgpui::Color { 212, 58, 77 }, 0.97);
    let fills = [
        kgpui::solid_background(first.ink, first.alpha),
        kgpui::linear_gradient(33, first, last, 0.10, 0.89),
        kgpui::linear_gradient(33, first, last, 0.10, 0.89, true),
        kgpui::pattern_slash(first, 3, 4),
        kgpui::checkerboard(first, 5),
        kgpui::linear_gradient(90, first, last, 0.5, 0.5),
    ];
    let samples = [7, 195, 495, 602, 817, 1521];
    let expected = [
        32, 90, 185, 159, 30, 188, 123, 244, 32, 90, 185, 184, 32, 90, 185, 184, 30, 188, 123, 244, 31, 143, 152, 212,
        121, 75, 133, 188, 36, 186, 120, 247, 110, 77, 139, 212, 153, 68, 112, 226, 30, 188, 123, 244, 63, 134, 133, 224,
        135, 91, 138, 188, 38, 188, 121, 247, 124, 92, 144, 212, 162, 84, 117, 226, 30, 188, 123, 244, 72, 141, 135, 224,
        32, 90, 185, 137, 30, 190, 122, 240, 32, 90, 185, 25, 32, 90, 185, 0, 30, 199, 116, 221, 30, 183, 126, 120,
        32, 90, 185, 159, 30, 201, 115, 217, 32, 90, 185, 184, 32, 90, 185, 184, 30, 188, 123, 244, 30, 201, 115, 101,
        33, 91, 186, 161, 30, 189, 123, 245, 33, 91, 186, 184, 212, 58, 77, 247, 30, 188, 123, 244, 138, 115, 92, 250,
    ];
    let r = kgpui::Rect { 5, 7, 48, 32 };
    var scene = kgpui::Scene { .. };
    var index = 0;
    for bg in fills {
        let q = kgpui::PaintQuad { r, kgpui::CornerRadii { 9, 3, 5, 0 }, bg, kgpui::BorderWidths { 2, 4, 1, 3 },
            kgpui::rgba(kgpui::Color { 30, 201, 115 }, 0.85), kgpui::BorderStyle.Dashed };
        scene.reset();
        assert(scene.paint_quad(r, q, 1));
        for pixel in samples {
            for j in 4 {
                let value: i64 = scene.bytes[pixel * 4 + j];
                if j == 3 || scene.bytes[pixel * 4 + 3] != 0 { assert(abs(value - expected[index]) <= 1); }
                index++;
            }
        }
        // The two clips together must be pixel-identical to a single draw.
        for split in 1..48 {
            assert(scene.paint_quad(kgpui::Rect { 5, 7, split, 32 }, q, 2 * split));
            assert(scene.paint_quad(kgpui::Rect { 5 + split, 7, 48 - split, 32 }, q, 2 * split + 1));
            let left = scene.images.get(2 * split);
            let right = scene.images.get(2 * split + 1);
            assert(left && right);
            for y in 32 {
                let a = y * 48 * 4;
                let b = a + split * 4;
                let l = left.start + y * split * 4;
                let h = right.start + y * (48 - split) * 4;
                assert(scene.bytes[a..b] == scene.bytes[l..l + split * 4]);
                assert(scene.bytes[b..a + 192] == scene.bytes[h..h + (48 - split) * 4]);
            }
        }
    }
    assert(index == expected.len);
}
// Same half-pixel positions and scale factors as QuadClip.tla.
fn snapped_splits() {
    var cases = 0;
    let gray = kgpui::rgba(kgpui::gray(127));
    let bg = kgpui::linear_gradient(90, gray, kgpui::rgba(kgpui::gray(255)));
    var scene = kgpui::Scene { .. };
    for xi in 9 {
        let x: f32 = (xi - 4) * 0.5;
        for width in 1..8 {
            let r = kgpui::Rect { x, 0, width * 0.5, 1 };
            let q = kgpui::PaintQuad { bounds: r, background: bg, .. };
            for cut in 0..width + 1 {
                let left = kgpui::Rect { x, 0, cut * 0.5, 1 };
                let right = kgpui::Rect { x + left.w, 0, r.w - left.w, 1 };
                for factor in 2..5 {
                    let scale: f32 = factor * 0.5;
                    let full = kgpui::quad_bounds(r, scale);
                    let a = kgpui::quad_bounds(left, scale);
                    let b = kgpui::quad_bounds(right, scale);
                    assert(full.x == a.x && a.x + a.w == b.x && a.w + b.w == full.w);
                    scene.reset();
                    assert(scene.paint_quad(r, q, 1, scale));
                    let length = scene.bytes.len;
                    assert(scene.paint_quad(left, q, 2, scale) && scene.paint_quad(right, q, 3, scale));
                    assert(scene.bytes.len == 2 * length);
                    let n = (a.w as i64) * 4;
                    let m = (b.w as i64) * 4;
                    for y in full.h as i64 {
                        let row = y * (n + m);
                        let lo = length + y * n;
                        let hi = length + n * (full.h as i64) + y * m;
                        assert(scene.bytes[row..row + n] == scene.bytes[lo..lo + n]);
                        assert(scene.bytes[row + n..row + n + m] == scene.bytes[hi..hi + m]);
                    }
                    cases++;
                }
            }
        }
    }
    assert(cases == 945);
}
fn main() {
    snapped_splits();
    reference();
    let mask = kgpui::Rect { -5, -5, 80, 80 };
    let r = kgpui::Rect { -0.5, 1.5, 20, 10 };
    let bg = kgpui::solid_background(kgpui::gray(0), 0.5);
    var q = kgpui::PaintQuad { bounds: r, background: bg, widths: kgpui::BorderWidths { 0.1, 0, 2.5, 0 },
        border: kgpui::rgba(kgpui::gray(255), 0.5), .. };
    let plan, valid = q.quad_plan(mask);
    assert(valid && plan.bounds == kgpui::Rect { 0, 1, 19, 10 });
    assert(plan.widths[0] == 1 && plan.widths[2] == 2 && plan.widths[3] == 0);
    let top = plan.quad_sample(9.5, 0.5);
    assert(top.a == 0.75 && abs(top.r - 0.66666667) < 0.0001);
    assert(plan.quad_sample(0.5, 5.5).a == 0.5 && plan.quad_sample(18.5, 8.5).a == 0.75);
    var scene = kgpui::Scene { .. };
    assert(scene.paint_quad(mask, q, 20, 1.5));
    let bytes = scene.bytes.len;
    assert(bytes > 0 && scene.paint_quad(mask, q, 20, 1.5) && scene.bytes.len == bytes);
    q.border.alpha = 0.25;
    assert(!scene.paint_quad(mask, q, 20, 1.5));
    q.widths.top = -1;
    assert(!scene.paint_quad(mask, q, 22));
    q.widths.top = 2;
    q.background = kgpui::checkerboard(q.border, 0);
    assert(!scene.paint_quad(mask, q, 23));
    assert(scene.commands.len == 2 && scene.bytes.len == bytes && scene.images.count == 1);
    let huge = kgpui::Rect { 0, 0, 4096, 4096 };
    q = kgpui::PaintQuad { bounds: huge, background: kgpui::solid_background(kgpui::gray(255)), .. };
    assert(scene.paint_quad(huge, q, 31) && scene.bytes.len == bytes);
    // Solid translucent, unrounded solid border, and uniform rounded solid quads
    // avoid CPU pixel rasterization and work at 4K/Retina dimensions.
    assert(scene.paint_quad(huge, q, 32, 1, 0.5) && scene.bytes.len == bytes);
    assert(scene.commands[scene.commands.len - 1].opacity == 0.5);
    let huge_border = kgpui::PaintQuad { bounds: huge, background: kgpui::solid_background(kgpui::gray(0), 0), widths: kgpui::uniform_border(2), border: kgpui::rgba(kgpui::gray(200), 0.75), .. };
    let before_border = scene.commands.len;
    assert(scene.paint_quad(huge, huge_border, 34) && scene.bytes.len == bytes && scene.commands.len == before_border + 4);
    let huge_rounded = kgpui::PaintQuad { bounds: huge, corners: kgpui::uniform_corners(8), background: kgpui::solid_background(kgpui::gray(128), 0.6), .. };
    assert(scene.paint_quad(huge, huge_rounded, 35) && scene.bytes.len == bytes);
    // 4K/Retina quad with BOTH solid fill and border (unrounded + rounded inset Stroke + over-thick fallback).
    let huge_both = kgpui::PaintQuad { bounds: huge, background: kgpui::solid_background(kgpui::gray(40), 0.9), widths: kgpui::uniform_border(2), border: kgpui::rgba(kgpui::gray(220), 1), .. };
    let before_both = scene.commands.len;
    assert(scene.paint_quad(huge, huge_both, 37) && scene.bytes.len == bytes && scene.commands.len == before_both + 5);
    let huge_round_both = kgpui::PaintQuad { bounds: huge, corners: kgpui::uniform_corners(8), background: kgpui::solid_background(kgpui::gray(40), 0.9), widths: kgpui::uniform_border(4), border: kgpui::rgba(kgpui::gray(220), 1), .. };
    let before_rb = scene.commands.len;
    assert(scene.paint_quad(huge, huge_round_both, 38) && scene.bytes.len == bytes && scene.commands.len == before_rb + 2);
    assert(scene.commands[before_rb + 1].rect == kgpui::Rect { 2, 2, 4092, 4092 });
    let huge_thick = kgpui::PaintQuad { bounds: huge, corners: kgpui::uniform_corners(8), background: kgpui::solid_background(kgpui::gray(0), 0), widths: kgpui::uniform_border(4096), border: kgpui::rgba(kgpui::gray(220), 1), .. };
    assert(scene.paint_quad(huge, huge_thick, 39) && scene.bytes.len == bytes);
    // Huge clipped finite rect must not overflow float-to-int span bounds.
    let giant = kgpui::Rect { -500000, -500000, 1000000, 1000000 };
    let giant_q = kgpui::PaintQuad { bounds: giant, corners: kgpui::uniform_corners(4), background: kgpui::solid_background(kgpui::gray(90), 1), .. };
    assert(scene.paint_quad(kgpui::Rect { 0, 0, 8, 8 }, giant_q, 40));
    // Non-vectorized huge rasters still respect the 4M-pixel raster cap.
    let huge_pattern = kgpui::PaintQuad { bounds: huge, background: kgpui::pattern_slash(kgpui::rgba(kgpui::gray(255), 0.5), 3, 4), .. };
    assert(!scene.paint_quad(huge, huge_pattern, 36));
    let before_zero = scene.commands.len;
    assert(scene.paint_quad(mask, q, 33, 1, 0) && scene.commands.len == before_zero);
    // Transparent pixels outside rounded corners and inside border-only quads must preserve
    // edge RGB at alpha=0 so straight-alpha GPU bilinear sampling never bleeds dark gray fringes.
    var clean_scene = kgpui::Scene { .. };
    let cb = kgpui::Rect { 0, 0, 32, 32 };
    let white_round = kgpui::PaintQuad { bounds: cb, corners: kgpui::uniform_corners(8), background: kgpui::solid_background(kgpui::gray(255)), .. };
    assert(clean_scene.paint_quad(cb, white_round, 1));
    assert(clean_scene.bytes[0] == 255 && clean_scene.bytes[1] == 255 && clean_scene.bytes[2] == 255 && clean_scene.bytes[3] == 0);
    let border_ink = kgpui::Color { 210, 214, 222 };
    let border_only = kgpui::PaintQuad { bounds: cb, corners: kgpui::uniform_corners(8), background: kgpui::solid_background(border_ink, 0), widths: kgpui::uniform_border(1), border: kgpui::rgba(border_ink, 1), .. };
    let b_off = clean_scene.bytes.len;
    assert(clean_scene.paint_quad(cb, border_only, 2));
    assert(clean_scene.bytes[b_off] == 210 && clean_scene.bytes[b_off + 1] == 214 && clean_scene.bytes[b_off + 2] == 222 && clean_scene.bytes[b_off + 3] == 0);
    let mid = b_off + (16 * 32 + 16) * 4;
    assert(clean_scene.bytes[mid] == 210 && clean_scene.bytes[mid + 1] == 214 && clean_scene.bytes[mid + 2] == 222 && clean_scene.bytes[mid + 3] == 0);
    print("Metal quad samples, 282 split renders, alpha, device snapping, clipping and image keys passed");
}

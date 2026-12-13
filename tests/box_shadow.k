import kgpui from "..";
import std;
import math;
// Alpha samples from the GPUI Metal rounded rectangle functions at
// 1.5x. Allow one quantization level for device math and rounding.
fn reference_samples() {
    let clip = kgpui::Rect { 0, 0, 80, 80 };
    let box = kgpui::Rect { 20.25, 22.5, 32, 24 };
    let radii = kgpui::CornerRadii { 8, 0, 4, 2 };
    let samples = [
        0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 3, 4, 0, 0, 0, 2, 6, 24, 31,
        0, 0, 1, 10, 32, 92, 111, 0, 0, 4, 35, 88, 184, 203, 0, 2, 14, 89, 171, 245, 251,
        0, 3, 26, 131, 214, 254, 255,
        0, 0, 0, 116, 126, 111, 111, 0, 0, 181, 103, 66, 52, 52, 0, 206, 130, 41, 15, 9, 9,
        110, 187, 94, 15, 2, 1, 1, 222, 177, 80, 9, 1, 0, 0, 224, 176, 79, 9, 1, 0, 0,
        224, 176, 79, 9, 1, 0, 0,
    ];
    var index = 0;
    for i in 2 {
        let layer = kgpui::BoxShadow { kgpui::Point { 1.25, -2 }, 2, 1.5, kgpui::gray(0), 1, i == 1 };
        let p, ok = kgpui::shadow_plan(clip, box, radii, layer, 1.5, 1);
        assert(ok && p.pixels.w == (if i == 0 { 71 } else { 49 }));
        for y in [0, 2, 5, 8, 11, 15, 19] {
            for x in [0, 2, 5, 9, 12, 18, 23] {
                let a = p.shadow_alpha(p.pixels.x + x + 0.5, p.pixels.y + y + 0.5);
                assert(abs((round(255 * a) as i64) - samples[index]) <= 1);
                index++;
            }
        }
    }
    assert(index == samples.len);
}
fn recycle() {
    var scene = kgpui::Scene { .. };
    let clip = kgpui::Rect { 0, 0, 1, 1 };
    let radii = kgpui::uniform_corners(0);
    for i in 1025 {
        let ink = kgpui::Color { (i / 256) as u8, (i % 256) as u8, 9 };
        assert(scene.paint_drop_shadows(clip, clip, radii, [kgpui::BoxShadow { ink: ink, .. }], i + 1));
    }
    assert(scene.shadow_tiles.count == 1 && scene.shadow_pixels.len == 4 && scene.bytes.len == 4100);
    for i in 1025 { assert(scene.bytes[i * 4] == i / 256 && scene.bytes[i * 4 + 1] == i % 256); }
    scene.reset();
    assert(scene.shadow_tiles.count == 1);
    scene.clear_shadow_cache();
    assert(scene.shadow_tiles.count == 0 && scene.shadow_pixels.len == 0);
}
// Exercise every assignment of the three slots in BoxShadow.tla.
fn batches() {
    let region = kgpui::Rect { 0, 0, 1, 1 };
    let corners = kgpui::uniform_corners(0);
    var scene = kgpui::Scene { .. };
    for code in 64 {
        scene.reset();
        var layers = [kgpui::BoxShadow { .. }; 3];
        var fresh = 0;
        var conflict = false;
        var visible = 0;
        for i in 3 {
            let kind = (code >> (2 * i)) & 3;
            layers[i].ink = kgpui::gray((i + 1) as u8);
            if kind == 0 { layers[i].inset = true; continue; }
            visible++;
            if kind == 2 { fresh++; continue; }
            var old = layers[i];
            if kind == 3 { old.ink = kgpui::gray(88); conflict = true; }
            assert(scene.paint_drop_shadows(region, region, corners, [old], i + 1));
        }
        let before = scene.commands.len;
        let valid = !conflict && fresh <= 1;
        assert(scene.paint_shadow_layers(region, region, corners, layers, 1, false, 1, 1, 1) == valid);
        assert(scene.commands.len == before + (if valid { visible } else { 0 }));
        assert(scene.images.count == before + (if valid { fresh } else { 0 }));
        assert(scene.bytes.len == 4 * scene.images.count);
        if !valid { continue; }
        var at = before;
        for i in 3 {
            if layers[i].inset { continue; }
            match scene.commands[at].paint {
                Image image => { assert(image.key == i + 1 && scene.bytes[image.start] == i + 1); },
                _ => { assert(false); },
            };
            at++;
        }
    }
}
fn main() {
    batches();
    reference_samples();
    recycle();
    let clip = kgpui::Rect { 0, 0, 200, 200 };
    let box = kgpui::Rect { 20, 30, 32, 24 };
    let radii = kgpui::CornerRadii { 8, 0, 4, 0 };
    let edge = kgpui::BoxShadow { spread_radius: 1.5, ink: kgpui::gray(93), .. };
    let inner = kgpui::BoxShadow { offset: kgpui::Point { 3, 0 }, spread_radius: 1, ink: kgpui::gray(173), inset: true, .. };
    let soft = kgpui::BoxShadow { offset: kgpui::Point { 0, 2 }, blur_radius: 8, spread_radius: -1, opacity: 0.38, .. };
    let layers = [edge, inner, soft];
    let a, valid = kgpui::shadow_plan(clip, box, radii, edge, 2, 1);
    assert(valid && a.pixels.x == 37 && a.pixels.y == 57 && a.pixels.w == 70 && a.pixels.h == 54);
    assert(a.shadow_alpha(37.5, 57.5) == 0 && a.shadow_alpha(106.5, 57.5) == 1);
    assert(a.shadow_alpha(37.5, 110.5) == 1 && a.shadow_alpha(106.5, 110.5) == 0);
    let b, ok = kgpui::shadow_plan(clip, box, radii, inner, 1, 0.75);
    assert(ok && b.pixels == box && b.shadow_alpha(20.5, 30.5) == 0);
    assert(b.shadow_alpha(23.5, 40.5) == 0.75 && b.shadow_alpha(24.5, 40.5) == 0);
    assert(b.shadow_alpha(53.5, 40.5) == 0);
    var scene = kgpui::Scene { .. };
    assert(scene.paint_drop_shadows(clip, box, radii, layers, 10));
    assert(scene.commands.len == 2 && scene.images.contains(10) && scene.images.contains(12) && !scene.images.contains(11));
    assert(scene.paint_inset_shadows(clip, box, radii, layers, 10));
    assert(scene.commands.len == 3 && scene.images.contains(11));
    let bytes = scene.bytes.len;
    let moved = kgpui::Rect { 50, 30, 32, 24 };
    assert(scene.paint_inset_shadows(clip, moved, radii, layers, 10));
    assert(scene.commands.len == 4 && scene.bytes.len == bytes && scene.commands[3].rect.x == 50);
    // A bad second layer must not leave the first command, image or bytes.
    var invalid = edge;
    invalid.opacity = 2;
    assert(!scene.paint_drop_shadows(clip, box, radii, [edge, invalid], 19));
    assert(!scene.paint_drop_shadows(clip, box, radii, [edge, soft], 9));
    assert(!scene.images.contains(19) && !scene.images.contains(9) && scene.commands.len == 4 && scene.bytes.len == bytes);
    assert(!scene.paint_drop_shadows(clip, box, radii, layers, 1, 0));
    assert(!scene.paint_drop_shadows(clip, box, radii, layers, 9007199254740991));
    let tiny = kgpui::Rect { 30.25, 40.25, 20, 20 };
    for scale in [1.0, 1.25, 1.5, 2.0, 3.0] {
        for blur in [0, 4] {
            let gone = kgpui::BoxShadow { blur_radius: blur, spread_radius: -10, .. };
            assert(scene.paint_drop_shadows(clip, tiny, radii, [gone], 20, scale as f32));
            assert(scene.commands.len == 4);
            for spread in [10.0, 12.3, 15.0, 30.0] {
                let full = kgpui::BoxShadow { blur_radius: blur, spread_radius: spread as f32, inset: true, .. };
                let p, ready = kgpui::shadow_plan(clip, tiny, radii, full, scale as f32, 1);
                assert(ready && p.shadow_alpha(40 * (scale as f32), 50 * (scale as f32)) == 1);
            }
        }
    }
    let square = kgpui::uniform_corners(0);
    let large = kgpui::Rect { -10000, -10000, 20000, 20000 };
    let sliver = kgpui::Rect { 5, 6, 2, 1 };
    assert(scene.paint_drop_shadows(sliver, large, square, [edge], 33, 2));
    assert(scene.bytes.len == bytes + 32 && scene.commands[4].rect == sliver);
    assert(!scene.paint_drop_shadows(large, large, square, [edge], 34));
    let blur = kgpui::BoxShadow { blur_radius: 2, .. };
    let field, good = kgpui::shadow_plan(clip, box, square, blur, 1, 1);
    assert(good && abs(field.shadow_alpha(20, 42) - 0.5) < 0.0001);
    for i in 16 {
        let value = field.shadow_alpha(14.5 + i, 42);
        assert(value <= field.shadow_alpha(15.5 + i, 42) && value == field.shadow_alpha(57.5 - i, 42));
    }
    // Verify image_rgba rejects mismatched version/dimensions for an existing key,
    // and raster_cache does not retain >16 MB tiles in shadow_pixels.
    let px = [255 as u8, 0, 0, 255];
    assert(scene.image_rgba(clip, kgpui::Rect { 0, 0, 1, 1 }, 500, 1, 1, 1, px));
    assert(!scene.image_rgba(clip, kgpui::Rect { 0, 0, 1, 1 }, 500, 2, 1, 1, px));
    var big_scene = kgpui::Scene { .. };
    let start = big_scene.begin_raster(999, 16777220);
    assert(start == 0 && big_scene.shadow_pixels.len == 16777220);
    big_scene.finish_raster(999, start);
    assert(big_scene.shadow_pixels.len == 0 && !big_scene.shadow_tiles.contains(999));
    let giant_box = kgpui::Rect { -500000, -500000, 1000000, 1000000 };
    assert(scene.paint_drop_shadows(kgpui::Rect { 0, 0, 8, 8 }, giant_box, square, [edge], 35));
    print("Box shadow coverage, corners, spread, clipping, collapse and transactional cache passed");
}

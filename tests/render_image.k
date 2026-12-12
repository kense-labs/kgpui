import kgpui from "..";
import std;
// Same two-pixel canvas and three patches as ImageDisposal.tla.
fn disposal_cases() {
    for code in 216 {
        var image = kgpui::RenderImage { width: 2, height: 1, .. };
        var canvas:    u8[8] = [0; 8];
        var reference: u8[2] = [0; 2];
        var value = code;
        for i in 3 {
            let x = value % 2;
            let op = (value / 2) % 3;
            value /= 6;
            let frame = kgpui::FrameControl { x: x, w: 1, h: 1, delay_us: 1, dispose: op, .. };
            let patch = [(i + 1) as u8, 0, 0, 255];
            image.apng_frame(canvas, frame, patch);
            let saved = reference[x];
            reference[x] = patch[0];
            for j in 2 { assert(image.pixels[8 * i + 4 * j] == reference[j]); }
            if op == 1 { reference[x] = 0; }
            if op == 2 { reference[x] = saved; }
            for j in 2 { assert(canvas[4 * j] == reference[j]); }
        }
    }
}
fn main() {
    disposal_cases();
    var image = kgpui::RenderImage { .. };
    let bytes = embed_file("frames.png");
    assert(image.decode_render_png(bytes));
    assert(image.width == 3 && image.height == 2 && image.plays == 2 && image.frames.len == 4);
    let ends = [10000, 30000, 60000, 100000];
    for i in 4 { assert(image.frames[i].end_us == ends[i]); }
    assert(image.pixels[24] == 127 && image.pixels[26] == 128 && image.pixels[27] == 255);
    assert(image.pixels[48] == 255 && image.pixels[50] == 0 && image.pixels[55] == 128);
    assert(image.pixels[79] == 0 && image.pixels[86] == 255 && image.pixels[91] == 0);
    for i in 201 {
        let s = image.sample_image(i * 1000);
        let phase = i % 100;
        let expected = if i >= 160 { 3 } else if phase < 10 { 0 } else if phase < 30 { 1 } else if phase < 60 { 2 } else { 3 };
        assert(s.index == expected);
        assert(s.wait_us == (if i >= 160 { -1 } else { ends[expected] - phase * 1000 }));
    }
    for plays in 4 {
        image.plays = plays;
        var frame = 0;
        var cycle = 1;
        var stop = 1;
        for tick in 25 {
            if tick == stop && !(cycle == plays && frame == 3) {
                frame++;
                if frame == 4 { frame = 0; cycle++; }
                stop += frame + 1;
            }
            let sample = image.sample_image(tick * 10000);
            assert(sample.index == frame);
            assert(sample.wait_us == (if cycle == plays && frame == 3 { -1 } else { (stop - tick) * 10000 }));
        }
    }
    let old = image.revision;
    for i in bytes.len { assert(!image.decode_render_png(bytes[..i]) && image.revision == old && image.frames.len == 4); }
    assert(image.decode_render_png(embed_file("poster.png")) && image.frames.len == 2 && image.plays == 0);
    assert(image.pixels[3] == 0 && image.pixels[5] == 255 && image.pixels[31] == 0 && image.pixels[34] == 255);
    assert(image.sample_image(334333).index == 0 && image.sample_image(334332).index == 1);
    assert(image.decode_render_png(embed_file("still.png")) && image.frames.len == 1 && image.sample_image(20).wait_us == -1);
    assert(!image.set_rgba(2, 1, [0, 1]) && image.width == 3);
    let source = kgpui::Asset { 1, 1, 12, 6 };
    let square = kgpui::Rect { 0, 0, 10, 10 };
    assert(source.fit_rect(square, kgpui::Fit.ScaleDown) == kgpui::Rect { 0, 2.5, 10, 5 });
    assert(source.fit_rect(square, kgpui::Fit.None) == kgpui::Rect { 0, 0, 12, 6 });
    let large = kgpui::Rect { 0, 0, 20, 20 };
    assert(source.fit_rect(large, kgpui::Fit.ScaleDown) == kgpui::Rect { 4, 7, 12, 6 });
    let style = kgpui::ImageStyle { fit: kgpui::Fit.Cover, corners: kgpui::uniform_corners(100), .. };
    let plan, valid = source.image_plan(square, square, style, 2);
    assert(valid && plan.source == kgpui::Rect { 3, 0, 6, 6 } && plan.radii[0] == 10);
    var scene = kgpui::Scene { .. };
    let rect = kgpui::Rect { 0, 0, 3, 2 };
    assert(scene.paint_image(rect, rect, image, 9, kgpui::ImageStyle { .. }, 5));
    assert(scene.bytes == image.pixels);
    assert(scene.paint_image(rect, rect, image, 9) && scene.bytes.len == 24 && scene.commands.len == 2);
    let mono = kgpui::ImageStyle { grayscale: true, opacity: 0.5, .. };
    assert(!scene.paint_image(rect, rect, image, 9, mono) && scene.bytes.len == 24);
    assert(scene.paint_image(rect, rect, image, 10, mono));
    assert(scene.bytes[24] == 54 && scene.bytes[25] == 54 && scene.bytes[26] == 54 && scene.bytes[27] == 128);
    assert(scene.bytes[28] == 182 && scene.bytes[32] == 18);
    var n = 0;
    for fit in [kgpui::Fit.Native, kgpui::Fit.None, kgpui::Fit.Fill, kgpui::Fit.ScaleDown, kgpui::Fit.Cover, kgpui::Fit.Contain] {
        for factor in 2..7 {
            let scale: f32 = factor * 0.5;
            let opts = kgpui::ImageStyle { fit, kgpui::CornerRadii { 2, 1, 5, 0 }, true, 0.75 };
            for cut in 1..10 {
                scene.reset();
                assert(scene.paint_image(square, square, image, 1, opts, 0, scale));
                let full = scene.images.get(1);
                assert(full);
                let width = full.width;
                let height = full.height;
                assert(scene.paint_image(kgpui::Rect { 0, 0, cut, 10 }, square, image, 2, opts, 0, scale));
                assert(scene.paint_image(kgpui::Rect { cut, 0, 10 - cut, 10 }, square, image, 3, opts, 0, scale));
                var offset = 0;
                for i in 2..4 {
                    let tile = scene.images.get(i);
                    if tile {
                        assert(tile.height == height);
                        for y in height {
                            let a = (y * width + offset) * 4;
                            let b = tile.start + y * tile.width * 4;
                            assert(scene.bytes[a..a + tile.width * 4] == scene.bytes[b..b + tile.width * 4]);
                        }
                        offset += tile.width;
                    }
                }
                assert(offset == width);
                n++;
            }
        }
    }
    print(n, " split image comparisons, APNG disposal, blending, source clips and frame selection passed");
}

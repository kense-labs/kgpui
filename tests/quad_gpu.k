import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
import math;
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Styled quads", 128, 96, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    let a = kgpui::rgba(kgpui::Color { 16, 44, 192 }, 0.8);
    let b = kgpui::rgba(kgpui::Color { 250, 80, 44 }, 0.4);
    var q = kgpui::PaintQuad {
        kgpui::Rect { 8, 8, 48, 72 }, kgpui::CornerRadii { 8, 0, 6, 12 },
        kgpui::linear_gradient(123, a, b, 0.1, 0.9, true), kgpui::BorderWidths { 1, 3, 4, 2 },
        kgpui::rgba(kgpui::gray(255), 0.75), kgpui::BorderStyle.Dashed,
    };
    var scene = kgpui::Scene { .. };
    var prior = 0;
    for frame in 5 {
        assert(host.begin_frame(tree, []));
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
        let x = if frame == 0 { 8 } else if frame == 1 { 12 } else { 13 };
        q.bounds.x = x;
        if frame == 3 { q.background = kgpui::pattern_slash(a, 2, 3); }
        if frame == 4 { q.background = kgpui::checkerboard(b, 4); }
        assert(scene.paint_quad(host.viewport, q, 11));
        let image = scene.images.get(11);
        assert(image && image.version >= 4503599627370496 && image.version < 9007199254740992);
        q.bounds.x += 64;
        assert(scene.paint_quad(kgpui::Rect { 64, 0, 30, 96 }, q, 12));
        assert(scene.paint_quad(kgpui::Rect { 94, 0, 34, 96 }, q, 13));
        assert(host.finish_frame(scene, images));
        let texture = images.entries.get(11);
        assert(texture && (texture.handle.id == prior) == (frame == 1));
        prior = texture.handle.id;
        let pixels = gfx::read_pixels(gfx::screen());
        var visible = 0;
        for y in 96 {
            let row = 4 * 128 * y;
            assert(pixels[row..row + 256] == pixels[row + 256..row + 512]);
            for u in 48 {
                if y < 8 || y >= 80 { continue; }
                let src = 4 * ((y - 8) * 48 + u);
                let alpha: i64 = scene.bytes[src + 3];
                for j in 3 {
                    let expected = (alpha * scene.bytes[src + j] + 127) / 255;
                    let actual: i64 = pixels[row + 4 * (x + u) + j];
                    assert(abs(expected - actual) <= 1);
                    if actual > 0 { visible++; }
                }
            }
        }
        assert(visible > 1000);
    }
    print("GPU gradient, dither phase, dashed corners, tiled clips, opacity and pattern replacement passed");
}

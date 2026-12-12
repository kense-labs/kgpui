import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Box shadows", 96, 80, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    var scene = kgpui::Scene { .. };
    let red = kgpui::Color { 255, 0, 0 };
    let green = kgpui::Color { 0, 255, 0 };
    let blue = kgpui::Color { 0, 0, 255 };
    let corners = kgpui::uniform_corners(0);
    var prior = 0;
    for frame in 4 {
        assert(host.begin_frame(tree, []));
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
        let x = if frame == 0 { 20 } else { 30 };
        let box = kgpui::Rect { x, 20, 40, 40 };
        let clip = kgpui::Rect { x - 6, 0, 64, 80 };
        let color = if frame < 2 { red } else { green };
        let layers = [
            kgpui::BoxShadow { spread_radius: 8, ink: color, .. },
            kgpui::BoxShadow { spread_radius: 4, ink: blue, inset: true, .. },
            kgpui::BoxShadow { spread_radius: 3, ink: kgpui::gray(255), opacity: 0.5, .. },
        ];
        let scale: f32 = if frame == 3 { 2 } else { 1 };
        assert(scene.paint_drop_shadows(clip, box, corners, layers, 31, scale));
        scene.draw(clip, box, red, kgpui::Paint.Fill { 0 });
        assert(scene.paint_inset_shadows(clip, box, corners, layers, 31, scale));
        assert(host.finish_frame(scene, images));
        let texture = images.entries.get(31);
        assert(texture);
        if frame == 1 { assert(texture.handle.id == prior); }
        if frame >= 2 { assert(texture.handle.id != prior); }
        prior = texture.handle.id;
        let pixels = gfx::read_pixels(gfx::screen());
        let row = 4 * (96 * 40 + x);
        assert(pixels[row - 28] == 0 && pixels[row - 27] == 0);
        assert(pixels[row - 20] == color.r && pixels[row - 19] == color.g);
        assert(pixels[row - 6] >= 127 && pixels[row - 6] <= 129);
        assert(pixels[row + 8] == 0 && pixels[row + 10] == 255);
        assert(pixels[row + 80] == 255 && pixels[row + 82] == 0);
    }
    assert(host.begin_frame(tree, []));
    scene.reset();
    scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
    let blur = kgpui::BoxShadow { blur_radius: 3, ink: kgpui::gray(255), .. };
    let bounds = kgpui::Rect { 28, 20, 40, 40 };
    assert(scene.paint_drop_shadows(host.viewport, bounds, kgpui::uniform_corners(8), [blur], 31));
    assert(host.finish_frame(scene, images));
    let actual = gfx::read_pixels(gfx::screen());
    for y in 80 {
        for x in 96 {
            let value = actual[4 * (y * 96 + x)];
            if x >= 19 && x < 77 && y >= 11 && y < 69 {
                let expected = scene.bytes[4 * ((y - 11) * 58 + x - 19) + 3];
                assert(value == expected);
            } else { assert(value == 0); }
        }
    }
    print("Box shadow layer order, clipping, texture reuse, revision changes and GPU blur pixels passed");
}

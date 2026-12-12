import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
import math;
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("HSLA", 128, 64, true));
    defer host.close(images);
    var scene = kgpui::Scene { .. };
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    let colors = [kgpui::red(), kgpui::green(), kgpui::blue(), kgpui::yellow()];
    let expected = [0xff0000, 0x008000, 0x0000ff, 0xffff00];
    for opacity in [1 as f32, 0.5, 0] {
        assert(host.begin_frame(tree, []));
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
        for i in 4 {
            let box = kgpui::Rect { 32 * i, 0, 32, 64 };
            let bg = kgpui::solid_background(colors[i]).opacity(opacity);
            assert(scene.paint_quad(host.viewport, kgpui::PaintQuad { bounds: box, background: bg, .. }, i + 1));
        }
        assert(host.finish_frame(scene, images));
        let pixels = gfx::read_pixels(gfx::screen());
        for i in 4 {
            for j in 3 {
                let expected_byte = ((expected[i] >> (16 - j * 8)) & 255) * opacity;
                assert(abs(pixels[i * 128 + 64 + j] - expected_byte) <= 1);
            }
        }
    }
    print("HSLA quads, opacity transitions and GPU channels passed");
}

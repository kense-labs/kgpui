import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;

fn main() {
    var image = kgpui::RenderImage { .. };
    assert(image.decode_image(embed_file("pattern.jpg")));
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Progressive JPEG", 128, 64, true));
    defer host.close(images);
    var scene = kgpui::Scene { .. };
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    assert(host.begin_frame(tree, []));
    scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
    let box = kgpui::Rect { 4, 4, 48, 35 };
    assert(scene.paint_image(host.viewport, box, image, 1, kgpui::ImageStyle { .. }, 0));
    assert(host.finish_frame(scene, images));
    let pixels = gfx::read_pixels(gfx::screen());
    for y in 35 {
        let at = ((4 + y) * 128 + 4) * 4;
        assert(pixels[at..at + 192] == image.pixels[y * 192..(y + 1) * 192]);
    }
    print("JPEG upload and GPU readback passed");
}

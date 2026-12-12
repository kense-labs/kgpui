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
    // An APP1 orientation of 6 rotates clockwise. Reuse the same image
    // key so the cache has to invalidate its original texture.
    let original = embed_file("pattern.jpg");
    var tagged: u8[>..<] = [255, 216, 255, 225, 0, 34, 69, 120, 105, 102, 0, 0,
        73, 73, 42, 0, 8, 0, 0, 0, 1, 0, 18, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0];
    tagged.append(original[2..]);
    var before: u8[>..<] = [];
    before.append(image.pixels);
    assert(image.decode_image(tagged) && image.width == 35 && image.height == 48);
    assert(host.begin_frame(tree, []));
    scene.reset();
    scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
    assert(scene.paint_image(host.viewport, kgpui::Rect { 4, 4, 35, 48 }, image, 1));
    assert(host.finish_frame(scene, images));
    let rotated = gfx::read_pixels(gfx::screen());
    for y in 35 {
        for x in 48 {
            let at = 4 * ((4 + x) * 128 + 4 + 34 - y);
            let src = 4 * (y * 48 + x);
            assert(rotated[at..at + 4] == before[src..src + 4]);
        }
    }
    print("JPEG upload, EXIF rotation, texture replacement and GPU readback passed");
}

import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    var image = kgpui::RenderImage { .. };
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Icon sizes", 128, 64, true));
    defer host.close(images);
    var scene = kgpui::Scene { .. };
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    for size in [8, 16, 32, 0] {
        if size == 0 { assert(image.decode_image(embed_file("runs.bmp"))); }
        else { assert(image.decode_render_ico(embed_file("sizes.ico"), size)); }
        assert(host.begin_frame(tree, []));
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(39), kgpui::Paint.Fill { 0 });
        let box = kgpui::Rect { 4, 4, image.width, image.height };
        assert(scene.paint_image(host.viewport, box, image, 1));
        assert(host.finish_frame(scene, images));
        let pixels = gfx::read_pixels(gfx::screen());
        for y in image.height {
            for x in image.width {
                let src = 4 * (y * image.width + x);
                let at = 4 * ((y + 4) * 128 + x + 4);
                for c in 3 {
                    let expect = if image.pixels[src + 3] == 0 { 39 } else { image.pixels[src + c] };
                    assert(pixels[at + c] == expect);
                }
            }
        }
    }
    print("PNG and DIB icon sizes, transparency, RLE replacement and GPU readback passed");
}

import kgpui from "..";
import kgpui.desktop;
import gfx;
import std; import math;

fn main() {
    var image = kgpui::RenderImage { .. };
    assert(image.decode_image(embed_file("layers.webp")));
    var app = kgpui::App<bool> { .. };
    let owner = app.open_window(1);
    var player = kgpui::ImagePlayer { .. };
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Animated WebP", 128, 64, true));
    defer host.close(images);
    var scene = kgpui::Scene { .. };
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    let times = [0, 17, 56, 139, 165, 240];
    for i in times.len {
        if i > 0 { assert(app.poll_timer(times[i]).serial == player.timer && app.take_frame(owner)); }
        let frame = app.play_image(owner, player, image, times[i], 4);
        assert(frame == i % 5);
        assert(host.begin_frame(tree, []));
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(27), kgpui::Paint.Fill { 0 });
        let box = kgpui::Rect { 4, 4, 32, 19 };
        assert(scene.paint_image(host.viewport, box, image, 1, kgpui::ImageStyle { .. }, frame));
        assert(host.finish_frame(scene, images));
        let pixels = gfx::read_pixels(gfx::screen());
        for y in 19 {
            for x in 32 {
                let at = ((4 + y) * 128 + 4 + x) * 4;
                let src = 4 * ((frame * 19 + y) * 32 + x);
                for c in 3 {
                    let alpha: i64 = image.pixels[src + 3];
                    let expected = (alpha * image.pixels[src + c] + (255 - alpha) * 27 + 127) / 255;
                    assert(abs(expected - pixels[at + c]) <= 1);
                }
            }
        }
    }
    app.shutdown();
    print("Animated WebP timer, transparency, disposal and GPU playback passed");
}

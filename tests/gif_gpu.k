import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;

fn main() {
    var image = kgpui::RenderImage { .. };
    assert(image.decode_image(embed_file("tiles.gif")));
    var app = kgpui::App<bool> { .. };
    let owner = app.open_window(1);
    var player = kgpui::ImagePlayer { .. };
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Animated GIF", 128, 64, true));
    defer host.close(images);
    var scene = kgpui::Scene { .. };
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    let times = [0, 10, 30, 60, 100, 150];
    for i in times.len {
        if i > 0 { assert(app.poll_timer(times[i]).serial == player.timer && app.take_frame(owner)); }
        let frame = app.play_image(owner, player, image, times[i], 4);
        assert(frame == i % 5);
        assert(host.begin_frame(tree, []));
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(27), kgpui::Paint.Fill { 0 });
        let box = kgpui::Rect { 4, 4, 48, 35 };
        assert(scene.paint_image(host.viewport, box, image, 1, kgpui::ImageStyle { .. }, frame));
        assert(host.finish_frame(scene, images));
        let pixels = gfx::read_pixels(gfx::screen());
        for y in 35 {
            for x in 48 {
                let at = ((4 + y) * 128 + 4 + x) * 4;
                let src = 4 * ((frame * 35 + y) * 48 + x);
                for c in 3 {
                    let expected = if image.pixels[src + 3] == 0 { 27 } else { image.pixels[src + c] };
                    assert(pixels[at + c] == expected);
                }
            }
        }
    }
    app.shutdown();
    print("Animated GIF timer, transparency, disposal and GPU playback passed");
}

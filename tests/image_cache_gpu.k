import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;

fn main() {
    var cache = kgpui::ImageCache { .. };

    var app = kgpui::App<bool> { .. };
    let owner = app.open_window(1);
    let ticket = app.use_image(cache, owner, "tiles").ticket;
    assert(app.complete_image(cache, ticket, embed_file("tiles.gif")));
    var player = kgpui::ImagePlayer { .. };
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Cached GIF", 128, 64, true));
    defer host.close(images);
    var scene = kgpui::Scene { .. };
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    let times = [0, 10, 30, 60, 100, 150];
    for i in times.len {
        if i > 0 { assert(app.poll_timer(times[i]).serial == player.timer && app.take_frame(owner)); }
        let hit = cache.with_image(ticket) { info, frames, source =>
            let frame = app.play_frames(owner, player, info, frames, times[i], 4);
            assert(frame == i % 5);
            assert(host.begin_frame(tree, []));
            scene.reset();
            scene.draw(host.viewport, host.viewport, kgpui::gray(27), kgpui::Paint.Fill { 0 });
            let box = kgpui::Rect { 4, 4, 48, 35 };
            assert(scene.paint_frames(host.viewport, box, info, frames, source, 1, kgpui::ImageStyle { .. }, frame));
            assert(host.finish_frame(scene, images));
            let pixels = gfx::read_pixels(gfx::screen());
            for y in 35 {
                for x in 48 {
                    let at = ((4 + y) * 128 + 4 + x) * 4;
                    let src = 4 * ((frame * 35 + y) * 48 + x);
                    for c in 3 {
                        let expected = if source[src + 3] == 0 { 27 } else { source[src + c] };
                        assert(pixels[at + c] == expected);
                    }
                }
            }
        };
        assert(hit);
    }
    let pnm = cache.fetch_image("sample").ticket;
    assert(app.complete_image(cache, pnm, "P6 1 1 255 abc"));
    scene.reset();
    assert(host.begin_frame(tree, []));
    let ready = cache.with_image(pnm) { info, frames, source =>
        assert(scene.paint_frames(host.viewport, kgpui::Rect { 0, 0, 1, 1 }, info, frames, source, 2));
    };
    assert(ready && host.finish_frame(scene, images));
    let pixel = gfx::read_pixels(gfx::screen());
    assert(pixel[..3] == "abc");
    app.shutdown();
    print("Netpbm pixels, cached GIF timer, transparency, disposal and GPU playback passed");
}

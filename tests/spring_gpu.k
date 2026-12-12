import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Spring timer", 128, 64, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    var app = kgpui::App<bool> { .. };
    let owner = app.open_window(1);
    var player = kgpui::SpringPlayer { .. };
    let request = kgpui::Spring { 100, 20, 1 }.animate_spring(0);
    var scene = kgpui::Scene { .. };
    let times = [0, 100, 200, 300, 500, 2000];
    let positions = [0, 26, 59, 80, 95, 100];
    for i in times.len {
        if i > 0 { assert(app.poll_timer(times[i]).serial == player.timer); }
        assert(app.take_frame(owner));
        assert(app.play_spring(owner, player, request, 100, times[i], 2));
        assert(host.begin_frame(tree, []));
        let x = player.animation.state.position as! i64;
        assert(x == positions[i]);
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
        scene.draw(kgpui::Rect { x, 0, 4, 4 }, host.viewport, kgpui::gray(255), kgpui::Paint.Fill { 0 });
        assert(host.finish_frame(scene, images));
        let pixels = gfx::read_pixels(gfx::screen());
        for j in 128 { assert(pixels[j * 4] == (if j >= x && j < x + 4 { 255 } else { 0 })); }
    }
    assert(app.timers.len == 0);
    app.shutdown();
    print("Spring time samples and GPU pixel positions passed");
}

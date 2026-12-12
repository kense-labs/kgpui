import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Animation timeline", 128, 64, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    var app = kgpui::App<bool> { .. };
    let owner = app.open_window(1);
    var player = kgpui::AnimationPlayer { .. };
    let request = [kgpui::Animation { duration_ms: 1000, steps: 3, .. }, kgpui::Animation { duration_ms: 100, steps: 2, easing: kgpui::Easing.Quadratic, .. }];
    var scene = kgpui::Scene { .. };
    let times = [0, 334, 667, 1000, 1016, 1050, 1100];
    let positions = [0, 32, 64, 96, 0, 24, 96];
    for i in times.len {
        if i > 0 { assert(app.poll_timer(times[i]).serial == player.timer); }
        assert(app.take_frame(owner));
        let frame = app.play_animation(owner, player, request, times[i], 2);
        assert(frame.index == (if i < 4 { 0 } else { 1 }));
        assert(host.begin_frame(tree, []));
        let x = (frame.value * 96) as i64;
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
    print("Stepped animation handoff, easing and GPU pixel positions passed");
}

import kgpui from "..";
import std;

fn main() {
    var app = kgpui::App<bool> { .. };
    let w = app.open_window(1);
    assert(app.take_frame(w));
    var player = kgpui::SpringPlayer { .. };
    let config = kgpui::Spring { 100, 20, 1 };
    var request = config.animate_spring(0);
    assert(app.play_spring(w, player, request, 10, 0, 7) && app.wait_ms(0) == 16);
    assert(app.poll_timer(20).serial == player.timer);
    assert(app.play_spring(w, player, request, 20, 20, 7));
    var expected = kgpui::Motion { .. };
    assert(config.advance(expected, 10, 0.02) && player.animation.state == expected);
    request.playback = kgpui::SpringPlayback.Paused;
    assert(app.play_spring(w, player, request, 30, 100, 7) && app.timers.len == 0);
    assert(config.advance(expected, 20, 0.08) && player.animation.state == expected);
    request.playback = kgpui::SpringPlayback.Running;
    assert(app.play_spring(w, player, request, 40, 5000, 7) && player.animation.state == expected);
    assert(!app.play_spring(w, player, request, 40, 4999, 7) && app.timers.len == 1);
    assert(app.visibility(w, kgpui::WindowChange.Occlude));
    assert(app.play_spring(w, player, request, 40, 5100, 7) && app.timers.len == 0);
    assert(app.visibility(w, kgpui::WindowChange.Expose));
    assert(app.play_spring(w, player, request, 40, 5200, 7) && app.timers.len == 1);
    assert(app.play_spring(w, player, request, 40, 5200, 7, true) && app.timers.len == 0 && player.animation.state.position == 40);
    assert(app.play_spring(w, player, request, 50, 5300, 7) && app.timers.len == 1);
    assert(app.close_window(w) && app.timers.len == 0);
    let other = app.open_window(2);
    assert(!app.play_spring(w, player, request, 40, 5400, 7));
    assert(app.play_spring(other, player, request, 40, 5400, 7) && player.animation.state.position == 0);
    app.stop_spring(player);
    assert(app.timers.len == 0 && !player.started);
    app.shutdown();
    print("Spring timer, retargeting, pause, exposure, reduced motion and window generation passed");
}

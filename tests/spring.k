import kgpui from "..";
import std;
import math;
fn main() {
    for d in [0.0, 8.0, 19.999999, 20.0, 20.000001, 30.0, 2000.0] {
        let config = kgpui::Spring { 100, d, 1 };
        let start = kgpui::Motion { 1, -3 };
        var single = start;
        assert(config.advance(single, 10, 1));
        let transition = config.propagator(1.0 / 60);
        var repeated = start;
        for i in 60 { assert(transition.apply_spring(repeated, 10)); }
        assert(abs(single.position - repeated.position) < 1e-9 && abs(single.velocity - repeated.velocity) < 1e-9);
        var moving = start;
        assert(config.track(moving, kgpui::Motion { 10, -4 }, 1));
        var split = start;
        for i in 60 { assert(config.track(split, kgpui::Motion { 10 - i / 15.0, -4 }, 1.0 / 60)); }
        assert(abs(moving.position - split.position) < 1e-9 && abs(moving.velocity - split.velocity) < 1e-9);
        let time = config.settle_time(start, 10);
        if d == 0 { assert(time < 0); continue; }
        assert(time > 0);
        for i in 200 {
            var trial = start;
            assert(config.advance(trial, 10, time + i * 0.01) && config.is_settled(trial, 10, 0.001000001));
        }
    }
    let config = kgpui::Spring { 100, 20, 1 };
    let curve = config.sampled_easing();
    assert(curve.seconds > 0 && curve.ease(-1) == 0 && curve.ease(1) == 1 && curve.ease(0.5) > 0.5);
    var animation = config.animate_spring(1);
    assert(animation.tick(10, 0.1) && animation.state.velocity > 0);
    let hold = animation.state;
    animation.playback = kgpui::SpringPlayback.Paused;
    assert(animation.tick(13, 2) && animation.state == hold);
    animation.playback = kgpui::SpringPlayback.Running;
    assert(animation.tick(-1, 0) && animation.state == hold);
    assert(animation.tick(-1, 0.01) && animation.state.velocity < hold.velocity);
    animation.playback = kgpui::SpringPlayback.Stopped;
    let pos = animation.state.position;
    assert(animation.tick(50, 0.1) && animation.state.position == pos && animation.state.velocity == 0);
    animation.playback = kgpui::SpringPlayback.Completed;
    assert(animation.tick(50, 0.1) && animation.state.position == 50);
    animation.playback = kgpui::SpringPlayback.Cancelled;
    assert(animation.tick(50, 0.1) && animation.state.position == 1);
    animation.playback = kgpui::SpringPlayback.Running;
    assert(animation.tick(10, 0.01, true) && animation.state.position == 10 && animation.state.velocity == 0);
    assert(!animation.tick(50, -1) && animation.state.position == 10);
    assert(!kgpui::Spring { 0, 1, 1 }.advance(animation.state, 3, 1) && animation.state.position == 10);
    assert(config.settle_time(animation.state, 10) == 0 && config.settle_time(animation.state, 11, 0) < 0);
    var steady = kgpui::Motion { 9.2, 4 };
    assert(config.track(steady, kgpui::Motion { 10, 4 }, 1) && abs(steady.position - 13.2) < 1e-12 && steady.velocity == 4);
    assert(config.track(steady, kgpui::Motion { 10, 4 }, 1, true) && steady.position == 14 && steady.velocity == 0);
    print("Spring playback and energy bounds passed");
}

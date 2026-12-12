import kgpui from "..";
import std;
import math;
fn main() {
    var clock = kgpui::Timeline { .. };
    let three = kgpui::Animation { duration_ms: 1000, steps: 3, max_fps: 1, .. };
    let looped = kgpui::Animation { duration_ms: 100, playback: kgpui::Playback.Repeat, .. };
    let chain = [three, looped];
    assert(clock.sample_animation(chain, 100).wait_ms == 334);
    assert(clock.sample_animation(chain, 433).phase == 0);
    let second = clock.sample_animation(chain, 434);
    assert(second.phase == 1.0 / 3 && second.wait_ms == 333);
    let last = clock.sample_animation(chain, 1099);
    assert(last.phase == 2.0 / 3 && last.wait_ms == 1);
    let hand = clock.sample_animation(chain, 1100);
    assert(hand.index == 0 && hand.phase == 1 && !hand.done && hand.wait_ms == 16);
    assert(clock.sample_animation(chain, 1150).value == 0.5);
    assert(clock.sample_animation(chain, 1200).value == 1);
    assert(clock.sample_animation(chain, 1300).value == 0);
    let still = clock.sample_animation(chain, 1370, 0, true);
    assert(still.done && still.index == 1 && still.value == 0 && still.wait_ms < 0);
    assert(clock.sample_animation([three], 1400).index == 0);
    let before = clock;
    assert(clock.sample_animation(chain, 1200).index < 0 && clock == before);
    assert(clock.sample_animation([], 1500).index < 0 && clock == before);
    assert(clock.sample_animation([kgpui::Animation { duration_ms: -1, .. }], 1500).index < 0 && clock == before);
    let sync = kgpui::Animation { duration_ms: 7, playback: kgpui::Playback.Synced, steps: 4, .. };
    let stamp = 9223372036854775807;
    let late = clock.sample_animation([sync], stamp, 3);
    assert(late.phase == 0.5 && late.wait_ms == 2);
    let q, r = kgpui::phase_ratio(stamp - 1, stamp - 2, stamp);
    assert(q == stamp - 3 && r == 2);
    var extreme = kgpui::Timeline { .. };
    let big = kgpui::Animation { duration_ms: stamp, playback: kgpui::Playback.Synced, steps: stamp - 1, .. };
    assert(extreme.sample_animation([big], stamp - 1).wait_ms == 1);
    for duration in 36 {
        for count in 25 {
            let a = kgpui::Animation { duration_ms: duration + 1, playback: kgpui::Playback.Synced, steps: count + 1, .. };
            var timeline = kgpui::Timeline { .. };
            for offset in duration + 1 {
                let sample = timeline.sample_animation([a], offset);
                let step = offset * (count + 1) / (duration + 1);
                assert(sample.phase == (step as f64) / (count + 1));
                assert(sample.wait_ms > 0);
                let due = offset + sample.wait_ms;
                assert((due - 1) * (count + 1) / (duration + 1) == step && due * (count + 1) / (duration + 1) > step);
            }
        }
    }
    var empty = kgpui::Timeline { .. };
    assert(empty.sample_animation([kgpui::Animation { .. }], 0).done);
    assert(kgpui::Animation { easing: kgpui::Easing.Quadratic, .. }.animate_value(0.5) == 0.25);
    assert(kgpui::Animation { easing: kgpui::Easing.InOut, .. }.animate_value(0.75) == 0.875);
    assert(kgpui::Animation { easing: kgpui::Easing.OutQuint, .. }.animate_value(0.5) == 0.96875);
    assert(kgpui::Animation { easing: kgpui::Easing.Heartbeat, .. }.animate_value(0.2) > 0.99);
    assert(kgpui::Animation { easing: kgpui::Easing.Pulse, low: 0.1, .. }.animate_value(0.25) == 1);
    assert(kgpui::Animation { bounce: true, .. }.animate_value(0.75) == 0.5);
    let spring = kgpui::Spring { 100, 4, 1 }.sampled_easing();
    assert(kgpui::Animation { easing: kgpui::Easing.Spring, spring: spring, .. }.animate_value(0.32 / spring.seconds) > 1);
    let capped = kgpui::Animation { duration_ms: 100, max_fps: 0.00000000000000001, .. };
    assert(capped.frame_interval(16) == stamp);
    assert(kgpui::Animation { max_fps: -5, .. }.frame_interval(23) == 23);
    assert(kgpui::Animation { max_fps: 2000, .. }.frame_interval(23) == 1);
    print("Animation chains, exact steps, large clocks, easing and reduced motion passed");
}

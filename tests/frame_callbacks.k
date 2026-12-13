import kgpui from "..";
import std;
fn record(action: i64) {
    return fn[action: i64](c: kgpui::FrameContext) -> kgpui::FrameEffect {
        kgpui::FrameEffect { action: action, value: c.now_ms + c.focus, .. }
    };
}
fn main() {
    var app = kgpui::App<bool> { .. };
    let a = app.open_window(1);
    let b = app.open_window(2);
    assert(app.take_frame(a) && app.take_frame(b) && app.wait_ms(0) == -1);
    let alarm = app.schedule(b, 120, 8);
    let first = app.on_next_frame(a, record(1));
    let other = app.on_next_frame(b, record(2));
    let third = app.on_next_frame(a, record(3));
    let fourth = app.on_next_frame(a, record(4));
    let gone = app.on_next_frame(a, record(5));
    assert(first > 0 && other > first && third > other && app.cancel_frame(gone) && !app.cancel_frame(gone));
    assert(app.next_wake(10) == 10 && app.wait_ms(10) == 0 && !app.take_frame(a));
    var trace: i64[>..<] = [];
    let n = app.run_frame_callbacks(a, 20) { current, e =>
        trace.push(e.effect.action);
        assert(e.context.owner.slot == a.slot && e.context.now_ms == 20);
        if e.context.serial == first {
            assert(current.cancel_frame(third) && !current.cancel_frame(first));
            current.entries[a.slot].value.input.focus = 7;
            for j in 100 {
                let queued = current.on_next_frame(a, record(10 + j));
                assert(queued > gone);
            }
            let nested = current.run_frame_callbacks(a, 21) { inner, event => trace.push(-1); };
            assert(nested == 0);
        } else {
            assert(e.context.serial == fourth && e.effect.value == 27);
        }
    };
    assert(n == 2 && trace == [1, 4] && app.frames.len == 101 && !app.take_frame(a));
    assert(app.visibility(a, kgpui::WindowChange.Occlude));
    let hidden = app.run_frame_callbacks(a, 24) { current, e => trace.push(-2); };
    assert(hidden == 0 && app.wait_ms(24) == 0);
    let ok = app.run_frame_callbacks(b, 25) { current, e => trace.push(e.effect.action); };
    assert(ok == 1 && trace == [1, 4, 2] && app.wait_ms(25) == 95 && app.next_wake(25) == 120);
    assert(app.visibility(a, kgpui::WindowChange.Expose) && app.take_frame(a) && app.wait_ms(25) == 0);
    let paused = app.run_frame_callbacks(a, 26) { current, e =>
        trace.push(e.effect.action);
        assert(current.visibility(a, kgpui::WindowChange.Minimize));
    };
    assert(paused == 1 && trace == [1, 4, 2, 10] && app.frames.len == 99);
    assert(app.visibility(a, kgpui::WindowChange.Restore) && app.take_frame(a));
    let rest = app.run_frame_callbacks(a, 27) { current, e =>
        assert(e.effect.action == trace.len + 7);
        trace.push(e.effect.action);
    };
    assert(rest == 99 && app.frames.len == 0 && !app.take_frame(a) && app.cancel_timer(alarm));
    let redraw = app.on_next_frame(b, fn[](c: kgpui::FrameContext) -> kgpui::FrameEffect {
        kgpui::FrameEffect { repaint: true, .. }
    });
    let ran = app.run_frame_callbacks(b, 28) { current, e => assert(e.context.serial == redraw); };
    assert(ran == 1 && app.take_frame(b) && !app.take_frame(b) && app.wait_ms(29) == -1);
    lifecycle();
    weak_updates();
    print("Frame callbacks preserved FIFO, reentrant scheduling, cancellation, visibility, and clean wakeups");
}
fn lifecycle() {
    var app = kgpui::App<i64> { .. };
    let a = app.open_window(1);
    let b = app.open_window(2);
    for i in 3 {
        let first = app.on_next_frame(a, record(i));
        let second = app.on_next_frame(b, record(i + 3));
    }
    var fresh = kgpui::Entity<kgpui::Window> { .. };
    let n = app.run_frame_callbacks(a, 0) { current, e =>
        assert(e.effect.action == 0 && current.close_window(a));
        fresh = current.open_window(3);
        let ticket = current.on_next_frame(fresh, record(8));
        assert(ticket > 0);
    };
    assert(n == 1 && fresh.slot == a.slot && fresh.generation != a.generation && app.frames.len == 4);
    assert(app.on_next_frame(a, record(7)) == 0 && app.close_window(b) && app.frames.len == 1);
    assert(app.on_next_frame(fresh, record(9)) > 0);
    let delivered = app.run_frame_callbacks(fresh, 1) { current, e =>
        assert(e.effect.action == 8);
        current.shutdown();
    };
    assert(delivered == 1 && app.stopped && app.frames.len == 0 && !app.frame_pending() && app.on_next_frame(fresh, record(1)) == 0);
}
fn weak_updates() {
    var app = kgpui::App<bool> { .. };
    let owner = app.open_window(1);
    var store = kgpui::Store<i64> { .. };
    let token = store.create(9);
    let observer = store.observe(token, 7);
    let ticket = app.on_next_frame(owner, fn[token: kgpui::Entity<i64>](ctx: kgpui::FrameContext) -> kgpui::FrameEffect {
        kgpui::FrameEffect { action: token.slot, value: token.generation, .. }
    });
    assert(ticket > 0 && store.destroy(token));
    let replacement = store.create(10);
    let watched = store.observe(replacement, 7);
    assert(replacement.slot == token.slot);
    let n = app.run_frame_callbacks(owner, 50) { current, e =>
        let handle = kgpui::Entity<i64> { e.effect.action, e.effect.value };
        if store.notify(handle) { let dirty = current.request_frame(owner); }
    };
    var views: i64[>..<] = [];
    store.flush(views);
    assert(n == 1 && views.len == 0);
}

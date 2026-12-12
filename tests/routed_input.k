import kgpui from "..";
import std;
fn main() {
    release_matrix();
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var actions: i64[>..<] = [];
    let root = tree.add(-1, 1, kgpui::Style { .. });
    let parent = tree.add(root, 2, kgpui::Style { basis: 80, .. });
    for i in 2 {
        let index = tree.add(parent, i + 3, kgpui::Style { basis: 40, .. });
        tree.interact(index, true, true);
    }
    tree.layout(kgpui::Rect { 0, 0, 120, 120 });
    var batch = kgpui::begin_input(state, kgpui::Point { -1, -1 }, actions);
    var trace: i64[>..<] = [];
    let routed = batch.route_input(tree, state, kgpui::WindowInput.Pointer { 10, 10, true, true }, [], actions) { e =>
        let id = if e.phase == kgpui::Phase.Capture { e.current } else { -e.current };
        trace.push(id);
        kgpui::EventReply { .. }
    };
    assert(!routed && state.focus == 3 && actions.len == 1 && actions[0] == 3);
    assert(trace == [1, 2, 3, -3, -2, -1, 1, 2, 3, 1, 2, 3, 1, 2, 3, -3, -2, -1, 1, 2, 3, -3, -2, -1]);
    actions.clear();
    trace.clear();
    let move = batch.route_input(tree, state, kgpui::WindowInput.Pointer { 10, 60, false, false }, [], actions) { e =>
        if e.kind == kgpui::EventKind.Leave || e.kind == kgpui::EventKind.Enter {
            assert(e.related != e.target);
            trace.push(e.current);
        }
        kgpui::EventReply { .. }
    };
    assert(!move && trace == [3, 4] && state.hover == 4 && state.focus == 3);
    assert(tree.contains_target(2, 4) && !tree.contains_target(3, 4));
    let key = kgpui::WindowInput.Key { 10, 2, true, false, true, false, false };
    trace.clear();
    let tab = batch.route_input(tree, state, key, [], actions) { e =>
        trace.push(e.current);
        if e.kind == kgpui::EventKind.KeyDown { assert(e.keyboard && e.modifiers == 2 && e.code == 10); }
        kgpui::EventReply { stop: e.kind == kgpui::EventKind.KeyDown && e.current == 2, .. }
    };
    assert(!tab && state.focus == 4 && trace == [1, 2, 3, 4]);
    trace.clear();
    let denied = batch.route_input(tree, state, key, [kgpui::Binding { 4, 10, 2, 100 }], actions) { e =>
        assert(e.prevented == (trace.len > 0));
        trace.push(e.current);
        kgpui::EventReply { prevent: e.current == 1, action: if e.current == 4 { 72 } else { 0 }, .. }
    };
    assert(denied && state.focus == 4 && trace == [1, 2, 4, 4, 2, 1] && actions == [72, 72]);
    actions.clear();
    let press = batch.route_input(tree, state, kgpui::WindowInput.Pointer { 10, 10, true, false }, [], actions) { e => kgpui::EventReply { .. } };
    assert(!press && state.capture == 3);
    let up = batch.route_input(tree, state, kgpui::WindowInput.Pointer { 10, 55, false, true }, [], actions) { e =>
        if e.kind == kgpui::EventKind.PointerUp {
            assert(e.button == kgpui::PointerButton.Primary && e.target == 3 && e.hit == 4);
        }
        kgpui::EventReply { prevent: true, .. }
    };
    assert(up && state.capture == 0 && state.hover == 4 && actions.len == 0);
    let shortcut = batch.route_input(tree, state, kgpui::WindowInput.Key { 55, 0, true, false, false, false, true }, [kgpui::Binding { 3, 55, 0, 99 }], actions) { e =>
        assert(e.kind != kgpui::EventKind.Click);
        kgpui::EventReply { .. }
    };
    assert(!shortcut && actions == [99]);
    let activation = batch.route_input(tree, state, kgpui::WindowInput.Key { 55, 0, true, false, false, false, true }, [], actions) { e =>
        if e.kind == kgpui::EventKind.Click { assert(e.keyboard && e.target == 3); }
        kgpui::EventReply { prevent: e.kind == kgpui::EventKind.Click, .. }
    };
    assert(activation && actions == [99]);
    trace.clear();
    let lost = batch.route_input(tree, state, kgpui::WindowInput.Blur, [], actions) { e =>
        assert(e.kind == kgpui::EventKind.Leave || e.kind == kgpui::EventKind.FocusOut);
        trace.push(e.current);
        kgpui::EventReply { prevent: true, .. }
    };
    assert(!lost && trace == [4, 2, 1, 3, 2, 1] && state.focus == 0 && state.hover == 0);
    let late = batch.route_input(tree, state, key, [], actions) { e => trace.push(e.current); kgpui::EventReply { .. } };
    assert(!late && trace.len == 6 && actions == [99]);
    print("Routed pointer, keyboard, focus, hover, shortcuts, capture and cancellation passed");
}

// Exercise every capture/bubble stop and prevent combination from RoutedInput.
fn release_matrix() {
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { flow: kgpui::Flow.Stack, .. });
    let panel = tree.add(root, 2, kgpui::Style { basis: 100, .. });
    let leaf = tree.add(panel, 3, kgpui::Style { basis: 40, .. });
    tree.interact(leaf, true, true);
    tree.layout(kgpui::Rect { 0, 0, 100, 100 });
    var state = kgpui::State { .. };
    var actions: i64[>..<] = [];
    var cases = 0;
    for modal in 2 {
        if modal == 1 { assert(tree.open_scope(state, panel)); }
        let steps = 6 - 2 * modal;
        let masks = if modal == 0 { 64 } else { 16 };
        for hit in 2 {
            for stop in 0..steps + 1 {
                for mask in masks {
                    state = kgpui::State { focus: 3, capture: 3, hover: 3, .. };
                    var batch = kgpui::begin_input(state, kgpui::Point { 5, 5 }, actions);
                    var n = 0;
                    var veto = false;
                    var clicks = 0;
                    let sequence = [1, 2, 3, -3, -2, -1];
                    let up = kgpui::WindowInput.Pointer { 5, if hit == 1 { 5 } else { 120 }, false, true };
                    let consumed = batch.route_input(tree, state, up, [], actions) { e =>
                        var reply = kgpui::EventReply { .. };
                        if e.kind == kgpui::EventKind.PointerUp {
                            let id = if e.phase == kgpui::Phase.Capture { e.current } else { -e.current };
                            assert(n < steps && sequence[n + modal] == id && e.target == 3 && e.prevented == veto);
                            reply.prevent = (mask & (1 << n)) != 0;
                            veto = veto || reply.prevent;
                            n++;
                            reply.stop = stop == n;
                        }
                        if e.kind == kgpui::EventKind.Click { clicks++; }
                        reply
                    };
                    let expected = hit == 1 && !veto;
                    assert(state.capture == 0 && consumed == veto && n == (if stop == 0 { steps } else { stop }));
                    assert(clicks == (if expected { steps } else { 0 }) && actions.len == (if expected { 1 } else { 0 }));
                    cases++;
                }
            }
        }
    }
    assert(cases == 1056);
}

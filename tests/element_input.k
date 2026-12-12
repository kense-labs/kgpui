import kgpui from "..";
import std;

fn main() {
    decorations();
    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var state = kgpui::State { .. };
    var actions: i64[>..<] = [];
    let view = kgpui::Rect { 0, 0, 150, 100 };
    let built = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, kgpui::div(1).on_key_down(1).on_hover(2).on_click_event(3));
        let a = draft.child(root, kgpui::div(2).h(50).on_click(41).on_mouse_down(kgpui::PointerButton.Primary, 4).on_mouse_up(kgpui::PointerButton.Primary, 5).on_hover(6).on_focus_in(7).on_focus_out(8).on_key_down(9).on_key_up(10).on_mouse_move(11).on_scroll(12));
        let b = draft.child(root, kgpui::div(3).h(50).on_click(42).on_mouse_down_out(13).on_mouse_up_out(kgpui::PointerButton.Primary, 14));
        assert(draft.listen(root, kgpui::EventKind.PointerDown, 15, kgpui::Phase.Capture));
        assert(draft.listen(a, kgpui::EventKind.PointerDown, 16));
        assert(draft.listen(a, kgpui::EventKind.PointerDown, 17, kgpui::Phase.Bubble, kgpui::PointerButton.Secondary));
    };
    assert(built);
    var batch = kgpui::begin_input(state, kgpui::Point { -1, -1 }, actions);
    var trace: i64[>..<] = [];
    let click = batch.route_element_input(tree, state, kgpui::WindowInput.Pointer { 10, 10, true, true }, [], actions) { id, e =>
        trace.push(id);
        if id == 13 || id == 14 { assert(e.current == 3 && e.hit == 2 && e.phase == kgpui::Phase.Capture); }
        kgpui::EventReply { action: id + 100, .. }
    };
    assert(trace == [13, 15, 4, 16, 2, 6, 7, 14, 5, 3]);
    assert(actions == [113, 115, 104, 116, 102, 106, 107, 114, 105, 103, 2]);
    assert(!click && state.focus == 2 && state.capture == 0);
    trace.clear();
    actions.clear();
    let auxiliary = batch.route_element_input(tree, state, kgpui::WindowInput.Auxiliary { 10, 10, kgpui::PointerButton.Secondary, true, 2, 8 }, [], actions) { id, e =>
        assert(e.clicks == 2 && e.modifiers == 8);
        trace.push(id);
        if id == 17 { assert(e.prevented); }
        kgpui::EventReply { prevent: id == 16, .. }
    };
    assert(auxiliary && trace == [13, 15, 16, 17] && actions.len == 0);
    trace.clear();
    let key = batch.route_element_input(tree, state, kgpui::WindowInput.Key { 9, 1, true, false, true, false, false }, [], actions) { id, e =>
        assert(e.code == 9 && e.modifiers == 1 && e.keyboard);
        trace.push(id);
        kgpui::EventReply { stop: true, prevent: true, redraw: true, .. }
    };
    assert(key && trace == [9] && state.focus == 2 && batch.changed);
    trace.clear();
    let released = batch.route_element_input(tree, state, kgpui::WindowInput.Key { 9, 1, false, false, false, false, false }, [], actions) { id, e =>
        trace.push(id);
        kgpui::EventReply { .. }
    };
    assert(!released && trace == [10]);
    trace.clear();
    let wheel = batch.route_element_input(tree, state, kgpui::WindowInput.Wheel { 12, 8 }, [], actions) { id, e =>
        assert(e.modifiers == 8 && e.delta == 12);
        trace.push(id);
        kgpui::EventReply { prevent: true, .. }
    };
    assert(wheel && trace == [12]);
    trace.clear();
    for i in 3 {
        let input = kgpui::WindowInput.Pointer { 10, if i == 0 { 10 } else { 80 }, i == 0, i == 2 };
        let consumed = batch.route_element_input(tree, state, input, [], actions) { id, e =>
            if id == 11 || id == 5 { assert(e.target == 2 && e.hit == 3); }
            trace.push(id);
            kgpui::EventReply { prevent: id == 5, .. }
        };
        assert(consumed == (i == 2));
    }
    assert(state.capture == 0 && state.hover == 3 && actions.len == 0 && trace == [13, 15, 4, 16, 11, 6, 5]);
    trace.clear();
    let blurred = batch.route_element_input(tree, state, kgpui::WindowInput.Blur, [], actions) { id, e =>
        trace.push(id);
        kgpui::EventReply { .. }
    };
    assert(!blurred && state.focus == 0 && trace == [2, 8]);
    let prior = tree.listeners.len;
    let invalid = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, kgpui::div(1).on_hover(-1));
    };
    assert(!invalid && tree.listeners.len == prior && ui.listeners.len == prior);
    let replaced = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, kgpui::div(1));
    };
    assert(replaced && tree.listeners.len == 0 && tree.outside.len == 0 && ui.listeners.len == 0);
    overlay();
    print("Listener order, outside filters, focus, key prevention, wheel, capture, modal and rollback passed");
}

fn overlay() {
    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var state = kgpui::State { .. };
    var actions: i64[>..<] = [];
    let built = ui.render_elements(tree, state, kgpui::Rect { 0, 0, 200, 100 }) { draft =>
        let root = draft.child(-1, kgpui::div(1, kgpui::Style { flow: kgpui::Flow.Stack, .. }));
        let behind = draft.child(root, kgpui::div(2).absolute().inset(20).on_mouse_down_out(21));
        let modal = draft.child(root, kgpui::div(3).relative().on_mouse_down(kgpui::PointerButton.Primary, 22));
        let menu = draft.child(modal, kgpui::div(4).absolute().right(10).top(5).w(kgpui::percent(0.5)).h(70).on_mouse_down_out(23).occlude().cursor_pointer());
        var blocked = kgpui::div(5).absolute().inset_left(20).bottom(10).square(20).on_mouse_down_out(25);
        blocked.disabled = true;
        let disabled = draft.child(modal, blocked);
    };
    assert(built && tree.open_scope(state, 2));
    let r = tree.nodes[3].bounds;
    assert(r.x == 90 && r.y == 5 && r.w == 100 && r.h == 70);
    assert(tree.cursor_at(100, 10) == kgpui::CursorStyle.PointingHand);
    var batch = kgpui::begin_input(state, kgpui::Point { -1, -1 }, actions);
    var trace: i64[>..<] = [];
    for i in 2 {
        let handled = batch.route_element_input(tree, state, kgpui::WindowInput.Pointer { if i == 0 { 100 } else { 5 }, 10, true, false }, [], actions) { id, e =>
            trace.push(id);
            kgpui::EventReply { stop: id == 23, prevent: id == 23, .. }
        };
        assert(handled == (i == 1));
    }
    assert(trace == [22, 23] && tree.close_scope(state));
    trace.clear();
    let outside = batch.route_element_input(tree, state, kgpui::WindowInput.Pointer { 5, 10, true, false }, [], actions) { id, e =>
        trace.push(id);
        kgpui::EventReply { .. }
    };
    assert(!outside && trace == [21]);
}

fn decorations() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let built = ui.render_elements(tree, state, kgpui::Rect { 0, 0, 120, 40 }) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex());
        for i in 2 {
            let base = 2 + i * 3;
            let button = draft.child(root, kgpui::div(base).w(60).flex().on_click(50 + i));
            for j in 2 { let part = draft.child(button, kgpui::div(base + j + 1).w(20).on_hover(100 + j)); }
        }
    };
    assert(built);
    for a in 6 {
        for b in 6 {
            let down = kgpui::dispatch(state, tree.targets, kgpui::Input { x: a * 20 + 5, y: 15, down: true, .. });
            assert(down == 0 && state.focus == 2 + (a / 3) * 3);
            let up = kgpui::dispatch(state, tree.targets, kgpui::Input { x: b * 20 + 5, y: 15, up: true, .. });
            assert(ui.element_action(tree, up) == (if a / 3 == b / 3 { 50 + a / 3 } else { 0 }) && state.capture == 0);
        }
    }
}

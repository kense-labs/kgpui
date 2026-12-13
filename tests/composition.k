import kgpui from "..";
import std;
fn selected(e: kgpui::Element) -> kgpui::Element { e.bg(kgpui::white()).on_click(8) }
fn main() {
    conditions();
    transitions();
    rollback();
    let zero: i64        = 0;
    let some: const i64? = zero;
    let none: const i64? = null;
    let e = kgpui::div(1).when(false) { x => x.on_click(2) }.when_some(some) { x, v => x.on_click(v + 1) }.when_none(none) { x => x.h(20) };
    let f = e.when_else(true, selected) { x => x.on_click(3) };
    let action = f.map() { x => x.action };
    assert(action == 8 && e.action == 1);
    var ui = kgpui::Elements { .. };
    let parent = ui.child(-1, kgpui::div(1));
    let ok = ui.children(parent, [2, 3, 4]) { draft, p, index, id =>
        let added = draft.child(p, kgpui::div(id));
    };
    assert(ok && ui.records.len == 4);
    assert(ui.children(parent, [kgpui::div(5), kgpui::div(6)]));
    let opt: const kgpui::Element? = null;
    assert(ui.children(parent, opt));
    let done = ui.when_some(parent, some) { draft, p, v => let a = draft.child(p, kgpui::div(v + 7)); };
    assert(done && ui.records.len == 7);
}

fn fallback(ui: kgpui::Elements&, parent: i64) {
    let child = ui.child(parent, kgpui::div(90).h(16), "none");
}

struct Item { key: i64, enabled: bool }
fn conditions() {
    let empty: const Item? = null;
    let data = Item { key: 11, enabled: false };
    let some: const Item? = data;
    let flag = false;
    let off: const bool? = flag;
    var calls = 0;
    let template = kgpui::div(9).w(21).text_size(15);
    let built = template.when(false) { e => calls++; e.on_click(1) }
    .when_some(empty) { e, v => calls++; e.on_click(v.key) }
    .when_none(some) { e => calls++; e.on_click(2) }
    .when_some(some) { e, v => calls++; e.on_click(v.key) }
    .when_some(off) { e, v => assert(!v); calls++; e.h(28) };
    assert(calls == 2 && template.action == 0 && built.action == 11 && built.id == 9);
    let other = built.when_else(false, selected) { e => calls++; e.on_click(4) };
    assert(calls == 3 && other.action == 4 && other.font_size == 15);
    var ui = kgpui::Elements { .. };
    let parent = ui.child(-1, kgpui::div(1));
    let a = ui.when(parent, false) { draft, p => calls++; };
    let b = ui.when_none(parent, some) { draft, p => calls++; };
    let c = ui.when_some(parent, empty) { draft, p, v => calls++; };
    assert(a && b && c && calls == 3 && ui.records.len == 1);
    let d = ui.when_else(parent, true, fallback) { draft, p => calls++; };
    let f = ui.when_else(parent, false, fallback) { draft, p => calls++; let i = draft.child(p, kgpui::div(3)); };
    let g = ui.when_none(parent, empty) { draft, p => calls++; let i = draft.child(p, kgpui::div(4)); };
    assert(d && f && g && calls == 5 && ui.records.len == 4 && ui.bytes == "none");
    let child: const kgpui::Element? = built;
    assert(ui.children(parent, child) && ui.records[4].element.id == 9);
    assert(ui.children(parent, []) && ui.records.len == 5);
}

// Repeatedly filter and reorder one collection while a child has focus
// and pointer capture. The published tree must follow identity, not position.
fn transitions() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var semantics = kgpui::Semantics { .. };
    let viewport = kgpui::Rect { 0, 0, 160, 144 };
    for pass in 768 {
        let mask = (pass * 37) % 64;
        let shift = (pass / 64) % 6;
        var rows = [Item { .. }; 6];
        var expected: i64[>..<] = [];
        for i in 6 {
            let key = (shift + (if pass < 384 { i } else { 5 - i })) % 6;
            let visible = ((mask >> key) & 1) == 1;
            rows[i] = Item { key, visible };
            if visible { expected.push(key + 10); }
        }
        let held = state.capture;
        let survives = held >= 10 && ((mask >> (held - 10)) & 1) == 1;
        var visits = 0;
        let built = ui.render_elements(tree, state, viewport) { draft =>
            let root = draft.child(-1, kgpui::div(1).flex_col().text_size(14));
            let ok = draft.children(root, rows) { group, parent, index, item =>
                assert(index == visits);
                visits++;
                let included = group.when(parent, item.enabled) { body, p =>
                    let id = item.key + 10;
                    let e = kgpui::div(id).h(24).on_click(id + 100).when(item.enabled) { node => node.on_click_event(id + 200) };
                    let button = body.child(p, e, "", "按钮");
                    let nested = body.children(button, [kgpui::div(id + 300).h(2), kgpui::div(id + 400).h(2)]);
                    assert(nested);
                };
                assert(included);
            };
            assert(ok);
        };
        assert(built && visits == 6 && tree.nodes.len == 1 + 3 * expected.len);
        assert(ui.listeners.len == expected.len && tree.targets.len == expected.len);
        assert(ui.describe_elements(tree, state, semantics) && semantics.nodes.len == 1 + expected.len);
        assert(state.capture == (if survives { held } else { 0 }) && state.focus == state.capture && semantics.focus == state.focus);
        for i in expected.len {
            let id = expected[i];
            let node = 1 + i * 3;
            assert(tree.nodes[node].id == id && ui.records[node + 2].element.font_size == 14);
            assert(ui.listeners[i].owner == node && ui.listeners[i].id == id + 200);
            assert(semantics.nodes[i + 1].id == id && semantics.nodes[i + 1].parent == 0);
            assert(tree.hit_target(kgpui::Point { 40, i * 24 + 15 }) == id && semantics.semantic_hit(40, i * 24 + 15).id == id);
            assert(ui.element_action(tree, id) == id + 100);
        }
        if state.capture > 0 {
            let released = kgpui::dispatch(state, tree.targets, kgpui::Input { x: 40, y: 15, up: true, .. });
            assert(released == (if expected[0] == held { held } else { 0 }));
        }
        if expected.len > 0 {
            let pressed = kgpui::dispatch(state, tree.targets, kgpui::Input { x: 40, y: 15, down: true, .. });
            assert(state.capture == expected[0] && state.focus == expected[0]);
        }
    }
    print("768 conditional list transitions matched focus, capture, listeners and semantics");
}

fn rollback() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var scene = kgpui::Scene { .. };
    let viewport = kgpui::Rect { 0, 0, 100, 80 };
    let good = ui.render_elements(tree, state, viewport) { draft =>
        let root = draft.child(-1, kgpui::div(1));
        let first = draft.child(root, kgpui::div(2).size(40).on_click(52).on_click_event(62).bg(kgpui::white()), "", "保存");
    };
    let down = kgpui::dispatch(state, tree.targets, kgpui::Input { x: 20, y: 10, down: true, .. });
    assert(good && state.capture == 2);
    for fault in 12 {
        var visits = 0;
        let bad = ui.render_elements(tree, state, viewport) { draft =>
            let root = draft.child(-1, kgpui::div(11));
            let panel = draft.child(root, kgpui::div(12));
            var previous = -1;
            let done = draft.children(panel, [3, 4, 5]) { body, p, i, id =>
                visits++;
                let item = body.child(p, kgpui::div(id).on_click(id).on_click_event(id + 1), "", "discard");
                if i == 1 {
                    if fault == 0 { let stray = body.child(previous, kgpui::div(40)); }
                    if fault == 1 { let stray = body.child(root, kgpui::div(40)); }
                    if fault == 2 { let duplicate = body.child(item, kgpui::div(3)); }
                    if fault == 3 { let invalid = body.child(item, kgpui::div(40).on_click_event(0)); }
                    if fault == 4 { let invalid = body.child(item, kgpui::div(40), [255]); }
                    if fault == 5 { let invalid = body.children(previous, [kgpui::div(40)]); }
                    if fault == 8 { let invalid = body.listen(previous, kgpui::EventKind.Click, 80); }
                    if fault == 9 { let invalid = body.aria_label(previous, "changed"); }
                    if fault == 10 { let invalid = body.set_shadows(previous, []); }
                    if fault == 11 {
                        assert(body.children(item, [kgpui::div(60)]));
                        let stray = body.child(previous, kgpui::div(61));
                    }
                    if fault == 6 {
                        let nested = body.when(item, true) { group, entry =>
                            let invalid = group.child(p, kgpui::div(40));
                        };
                    }
                    if fault == 7 {
                        let nested = body.children(item, [1, 2]) { group, entry, j, v =>
                            let invalid = group.child(entry, kgpui::div(50).h(-4));
                        };
                    }
                }
                previous = item;
            };
            let deferred = fault == 2 || fault == 7;
            assert(done == deferred && visits == (if deferred { 3 } else { 2 }));
            assert(draft.scope.first == 0);
        };
        assert(!bad && !ui.failed && ui.bytes == "保存" && ui.records.len == 2);
        assert(ui.listeners.len == 1 && ui.listeners[0].id == 62 && ui.element_action(tree, 2) == 52);
        assert(state.focus == 2 && state.capture == 2 && tree.nodes.len == 2 && tree.hit_target(kgpui::Point { 20, 10 }) == 2);
        assert(ui.paint_elements(tree, state, scene) && scene.commands.len == 1);
    }
    let up = kgpui::dispatch(state, tree.targets, kgpui::Input { x: 20, y: 10, up: true, .. });
    assert(up == 2);
    print("Invalid nested groups preserved the previous frame and pending click");
}

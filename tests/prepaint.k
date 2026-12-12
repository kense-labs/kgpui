import kgpui from "..";
import std;
fn main() {
    matrix();
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var pass = kgpui::Prepaint { .. };
    let viewport = kgpui::Rect { 10, 20, 120, 100 };
    let ok = ui.render_elements(tree, state, viewport) { draft =>
        let root = draft.child(-1, kgpui::div(1, kgpui::Style { scroll: true, clip: true, .. }).on_children_prepainted(100));
        for i in 3 {
            let item = draft.child(root, kgpui::div(i + 2, kgpui::Style { basis: 60, .. }).on_children_prepainted(101 + i));
        }
    };
    assert(ok);
    tree.set_offset(0, 30);
    var trace: i64[>..<] = [];
    let notified = ui.prepaint_elements(tree, pass) { listener, parent, children =>
        trace.push(listener);
        if parent.id == 1 {
            assert(children.len == 3 && children[0].layout.y == 20 && children[0].bounds.y == -10 && children[0].visible.h == 30);
        }
        listener == 101
    };
    assert(notified && pass.redraw && trace == [101, 102, 103, 100]);
    assert(!pass.prepaint_order(1, [0, 1, 1]));
    assert(!pass.prepaint_order(1, [1, 0, -1]));
    assert(!pass.prepaint_order(1, [3, 1, 0]));
    assert(pass.prepaint_order(1, [2, 0, 1]) && !pass.prepaint_order(1, [2, 0, 1]));
    trace.clear();
    let reordered = ui.prepaint_elements(tree, pass) { listener, parent, children =>
        trace.push(parent.id);
        if parent.id == 4 {
            tree.set_offset(0, 70);
            assert(!pass.prepaint_order(1, [0, 1, 2]));
        }
        if listener == 100 {
            assert(children.len == 3 && children[0].id == 2 && children[1].id == 3 && children[2].id == 4);
            assert(children[0].visible.h == 30 && children[1].bounds.y == 50 && children[2].visible.h == 10);
        } else { assert(children.len == 0); }
        false
    };
    assert(reordered && !pass.redraw && trace == [4, 2, 3, 1]);
    trace.clear();
    let again = ui.prepaint_elements(tree, pass) { listener, parent, children =>
        trace.push(parent.id);
        if parent.id == 1 { assert(children[0].visible.h == 0 && children[0].layout.y == 20 && children[1].bounds.y == 10); }
        false
    };
    assert(again && trace == [2, 3, 4, 1]);
    for invalid in 2 {
        trace.clear();
        if invalid == 0 { assert(pass.prepaint_order(4, [0])); } else { assert(pass.prepaint_order(9, [])); }
        let rejected = ui.prepaint_elements(tree, pass) { listener, parent, children => trace.push(listener); true };
        assert(!rejected && trace.len == 0 && !pass.redraw && pass.calls.len == 0);
    }
    let hidden = ui.render_elements(tree, state, viewport) { draft =>
        let root = draft.child(-1, kgpui::div(1).on_children_prepainted(1));
        let a = draft.child(root, kgpui::div(2, kgpui::Style { basis: 30, .. }).on_children_prepainted(2));
        var b = kgpui::div(3).on_children_prepainted(3); b.hidden = true;
        let ignored = draft.child(root, b);
        let c = draft.child(root, kgpui::div(4, kgpui::Style { basis: 25, .. }).on_children_prepainted(4));
        let nested = draft.child(a, kgpui::div(5, kgpui::Style { basis: 20, .. }).on_children_prepainted(5));
    };
    assert(hidden && pass.prepaint_order(1, [2, 1, 0]));
    let branches = ui.prepaint_elements(tree, pass) { listener, parent, children =>
        trace.push(listener);
        if listener == 1 {
            assert(children.len == 3 && children[1].id == 3 && !children[1].displayed && children[1].bounds.h == 0);
            assert(children[2].id == 4 && children[2].bounds.y == 50);
        }
        if listener == 2 { assert(children.len == 1 && children[0].id == 5); }
        true
    };
    assert(branches && trace == [4, 5, 2, 1] && pass.redraw);
    for rtl in [false, true] {
        for reverse in [false, true] {
            let nested = ui.render_elements(tree, state, viewport) { draft =>
                let root = draft.child(-1, kgpui::div(1, kgpui::Style { clip: true, scroll: true, .. }));
                let row = draft.child(root, kgpui::div(2, kgpui::Style { rtl: rtl, basis: 150, clip: true, scroll: true, reverse: reverse, .. }).row().on_children_prepainted(9));
                for i in 3 { let child = draft.child(row, kgpui::div(i + 3, kgpui::Style { basis: 70, .. })); }
            };
            assert(nested);
            tree.set_offset(0, 20);
            tree.set_offset(1, 0);
            let x = tree.nodes[2].bounds.x;
            tree.set_offset(1, 35);
            let measured = ui.prepaint_elements(tree, pass) { listener, parent, children =>
                let first = children[0];
                assert(first.layout.x == x && first.layout.y == 0 && first.bounds.y == 0);
                assert(first.bounds.x == x + (if rtl != reverse { 35 } else { -35 }));
                assert(first.visible.h == 100);
                false
            };
            assert(measured && pass.calls.len == 1);
        }
    }
    let deep = ui.render_elements(tree, state, viewport) { draft =>
        var parent = -1;
        for i in 10000 { parent = draft.child(parent, kgpui::div(i + 1, kgpui::Style { basis: 50, .. }).on_children_prepainted(i + 1)); }
    };
    var count = 0;
    let delivered = ui.prepaint_elements(tree, pass) { listener, parent, children =>
        assert(listener == 10000 - count && children.len == (if count == 0 { 0 } else { 1 }));
        count++;
        false
    };
    assert(deep && delivered && count == 10000);
    print("Prepaint order, snapshots, nested scrolling, hidden slots, rollback and 10K depth passed");
}

// Same shape as verification/Prepaint.tla, numbered R=1, A=2, B=3, C=4.
fn matrix() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var pass = kgpui::Prepaint { .. };
    for mask in 8 {
        let built = ui.render_elements(tree, state, kgpui::Rect { 0, 0, 100, 100 }) { draft =>
            for i in 4 {
                var e = kgpui::div(i + 1, kgpui::Style { basis: 40, .. }).on_children_prepainted(i + 1);
                if i > 0 { e.hidden = (mask & (1 << (i - 1))) != 0; }
                let parent = if i == 0 { -1 } else if i == 3 { 1 } else { 0 };
                let index = draft.child(parent, e);
            }
        };
        assert(built);
        for swapped in [false, true] {
            var expected: i64[>..<] = [];
            if swapped && (mask & 2) == 0 { expected.push(3); }
            if (mask & 1) == 0 {
                if (mask & 4) == 0 { expected.push(4); }
                expected.push(2);
            }
            if !swapped && (mask & 2) == 0 { expected.push(3); }
            expected.push(1);
            for requests in 16 {
                if swapped { assert(pass.prepaint_order(1, [1, 0])); }
                var cursor = 0;
                let measured = ui.prepaint_elements(tree, pass) { listener, parent, children =>
                    assert(listener == expected[cursor] && parent.id == listener);
                    if listener == 1 { assert(children.len == 2 && children[0].id == 2 && children[1].id == 3); }
                    if listener == 2 { assert(children.len == 1 && children[0].id == 4); }
                    cursor++;
                    (requests & (1 << (listener - 1))) != 0
                };
                var redraw = false;
                for id in expected { if (requests & (1 << (id - 1))) != 0 { redraw = true; } }
                assert(measured && cursor == expected.len && pass.redraw == redraw);
            }
        }
    }
}

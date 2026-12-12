import kgpui from "..";
import std;
fn main() {
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let h = kgpui::scroll_handle(1);
    let viewport = kgpui::Rect { 10, 20, 120, 110 };
    assert(h.scroll_to_item(tree, 6) && h.children_count(tree) == 0 && h.top_item(tree) == -1);
    assert(!h.scroll_to_item(tree, -1) && !kgpui::scroll_handle(0).scroll_to_bottom(tree));
    for count in [3, 7] {
        let ok = tree.rebuild(state, viewport) { draft =>
            let root = draft.add(-1, 1, kgpui::Style { inset_y: 5, scroll: true, .. });
            for j in count {
                let index = draft.add(root, j + 2, kgpui::Style { basis: 40, .. });
                draft.interact(index, true, true);
            }
            true
        };
        assert(ok && h.children_count(tree) == count);
        if count == 3 { assert(tree.scroll_requests.len == 1 && h.offset(tree).y == 0); }
    }
    assert(tree.scroll_requests.len == 0 && h.offset(tree).y == -180 && h.max_offset(tree).y == 180);
    assert(h.bounds(tree).y == 25 && h.bounds(tree).h == 100 && h.is_scrolled_to_end(tree));
    let top, within = h.logical_scroll_top(tree);
    let bottom, extra = h.logical_scroll_bottom(tree);
    assert(top == 4 && within == -20 && bottom == 6 && extra == 0);
    let r, found = h.bounds_for_item(tree, 6);
    assert(found && r.y == 265 && tree.nodes[7].bounds.y == 85);
    assert(tree.targets.len == 7 && tree.targets[6].id == 8 && kgpui::inside(tree.targets[6].bounds, 20, 100));
    assert(h.scroll_to_item(tree, 5) && !tree.flush_scroll() && h.offset(tree).y == -180);
    assert(h.scroll_to_top_of_item(tree, 1) && tree.flush_scroll() && h.offset(tree).y == -40);
    assert(h.top_item(tree) == 1 && h.bottom_item(tree) == 3);
    assert(h.scroll_to_top(tree) && h.scroll_to_bottom(tree) && tree.scroll_requests.len == 1);
    assert(h.set_offset(tree, kgpui::Point { 30, -55 }) && tree.scroll_requests.len == 0 && h.offset(tree).y == -55);
    let anchor = h.scroll_anchor(tree);
    assert(anchor.item == 3 && anchor.within == -15);
    assert(!kgpui::scroll_handle(8).restore_scroll(tree, anchor) && h.restore_scroll(tree, anchor));
    let failed = tree.rebuild(state, viewport) { draft => false };
    assert(!failed && tree.scroll_requests.len == 1 && h.offset(tree).y == -55);
    let replaced = tree.rebuild(state, viewport) { draft =>
        let root = draft.add(-1, 1, kgpui::Style { inset_y: 5, scroll: true, .. });
        let inserted = draft.add(root, 999, kgpui::Style { basis: 25, .. });
        for j in 7 { let index = draft.add(root, j + 2, kgpui::Style { basis: 40, .. }); }
        true
    };
    assert(replaced && tree.scroll_requests.len == 0 && h.offset(tree).y == -80 && h.top_item(tree) == 2);
    let current = h.scroll_anchor(tree);
    assert(current.item == 3 && current.within == -15);
    assert(h.scroll_to_bottom(tree));
    let added = tree.add(0, 555, kgpui::Style { basis: 210, .. });
    tree.layout(viewport);
    assert(h.is_scrolled_to_end(tree) && h.bottom_item(tree) == 8);
    assert(h.scroll_to_item(tree, 8) && tree.flush_scroll() && h.offset(tree).y == -305);
    tree.nodes[added].hidden = true;
    tree.layout(viewport);
    let ignored, ok = h.bounds_for_item(tree, 8);
    assert(!ok && h.children_count(tree) == 9 && h.top_item(tree) == 5 && h.bottom_item(tree) == 7);
    assert(h.scroll_to_item(tree, 8) && !tree.flush_scroll() && h.cancel_scroll(tree) && !h.cancel_scroll(tree));
    assert(h.set_offset(tree, kgpui::Point { 0, 999 }) && h.offset(tree).y == 0);
    assert(h.set_offset(tree, kgpui::Point { 0, -999 }) && h.offset(tree).y == -205);
    axes();
    lifecycle();
    minimum_motion();
    print("Scroll requests, logical bounds, anchor restoration, overflow and direction passed");
}
fn axes() {
    for row in [false, true] {
        for rtl in [false, true] {
            for reverse in [false, true] {
                var tree = kgpui::Tree { .. };
                let h = kgpui::scroll_handle(7);
                let flow = if row { kgpui::Flow.Row } else { kgpui::Flow.Column };
                let root = tree.add(-1, 7, kgpui::Style { rtl: rtl, flow: flow, gap: 5, scroll: true, reverse: reverse, .. });
                for i in 6 { let item = tree.add(root, 10 + i, kgpui::Style { basis: 30, .. }); }
                let viewport = kgpui::Rect { 13, 14, 100, 100 };
                assert(h.scroll_to_item(tree, 4));
                tree.layout(viewport);
                let sign: f32 = if reverse != (row && rtl) { 1 } else { -1 };
                let position = h.offset(tree);
                assert((if row { position.x } else { position.y }) == 70 * sign && h.top_item(tree) == 2);
                assert(h.scroll_to_top_of_item(tree, 1) && tree.flush_scroll());
                let pos = h.offset(tree);
                assert((if row { pos.x } else { pos.y }) == 35 * sign);
                assert(h.scroll_to_bottom(tree) && tree.flush_scroll() && h.is_scrolled_to_end(tree));
                assert(h.scroll_to_top(tree) && tree.flush_scroll() && h.offset(tree).x == 0 && h.offset(tree).y == 0);
            }
        }
    }
}
fn lifecycle() {
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let h = kgpui::scroll_handle(2);
    let v = kgpui::Rect { 0, 0, 100, 90 };
    assert(h.set_offset(tree, kgpui::Point { 0, -30 }));
    let first = tree.rebuild(state, v) { draft =>
        let stack = draft.add(-1, 1, kgpui::Style { flow: kgpui::Flow.Stack, .. });
        let root = draft.add(stack, 2, kgpui::Style { scroll: true, .. });
        let anchor = draft.add(root, 3, kgpui::Style { basis: 50, .. });
        let other = draft.add(root, 4, kgpui::Style { basis: 90, .. });
        let panel = draft.add(stack, 5, kgpui::Style { .. });
        draft.pin_to(panel, anchor, 40, 16, 2)
    };
    assert(first && tree.pinned && h.offset(tree).y == -30 && tree.nodes[4].bounds.y == 22);
    assert(h.scroll_to_top(tree) && tree.flush_scroll() && tree.nodes[4].bounds.y == 52);
    assert(h.scroll_to_item(tree, 17) && !tree.flush_scroll());
    let replaced = tree.rebuild(state, v) { draft =>
        let root = draft.add(-1, 1, kgpui::Style { .. });
        true
    };
    assert(replaced && tree.scroll_requests.len == 0 && h.children_count(tree) == 0);
    let restored = tree.rebuild(state, v) { draft =>
        let root = draft.add(-1, 2, kgpui::Style { scroll: true, .. });
        for k in 3 { let index = draft.add(root, 100 + k, kgpui::Style { basis: 50, .. }); }
        h.scroll_to_bottom(draft)
    };
    assert(restored && h.offset(tree).y == -60 && tree.scroll_requests.len == 0);
    let anchor = h.scroll_anchor(tree);
    assert(anchor.item == 101 && h.restore_scroll(tree, anchor));
    tree.nodes[2].hidden = true;
    tree.layout(v);
    assert(tree.scroll_requests.len == 0 && h.offset(tree).y == -10);
    let cleared = tree.rebuild(state, v) { draft =>
        let root = draft.add(-1, 2, kgpui::Style { scroll: true, .. });
        true
    };
    assert(cleared && h.top_item(tree) == -1 && h.bottom_item(tree) == -1 && h.offset(tree).y == 0);
}

// Compare the selected offset against all feasible integer translations.
fn minimum_motion() {
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { gap: 1, scroll: true, .. });
    let h = kgpui::scroll_handle(1);
    for j in 6 {
        let item = tree.add(root, j + 10, kgpui::Style { basis: (j + 1) * 2, .. });
    }
    var cases = 0;
    for height in 3..20 {
        tree.layout(kgpui::Rect { 0, 0, 80, height });
        let limit = h.max_offset(tree).y as i64;
        for index in 6 {
            let rect, valid = h.bounds_for_item(tree, index);
            assert(valid);
            let a = rect.y as i64;
            let b = a + rect.h as i64;
            for start in 0..limit + 1 {
                assert(h.set_offset(tree, kgpui::Point { 0, -start }));
                assert(h.scroll_to_item(tree, index));
                let moved = tree.flush_scroll();
                let actual = -h.offset(tree).y as i64;
                assert(moved == (start != actual));
                if b - a > height { assert(actual == a); }
                else {
                    assert(actual <= a && actual + height >= b);
                    for pos in 0..limit + 1 {
                        if pos <= a && pos + height >= b { assert(abs(pos - start) >= abs(actual - start)); }
                    }
                }
                cases++;
            }
        }
    }
    print(cases, " minimum-motion cases passed");
}

import kgpui from "..";
import math;
import std;

fn id_order(tree: kgpui::Tree&) -> i64[>..<] {
    var out: i64[>..<] = [];
    for idx in tree.order { out.push(tree.nodes[idx].id); }
    out
}

fn node_index(tree: kgpui::Tree&, id: i64) -> i64 {
    let found = tree.ids.get(id);
    guard found else { assert(false); return -1; }
    found
}

fn test_resolve_anchor_math() {
    let vp = kgpui::Rect { 10, 20, 300, 200 };
    // All four corners without fitting.
    let tl = kgpui::resolve_anchor(vp, kgpui::Point { 100, 80 }, kgpui::Size { 40, 20 },
        kgpui::AnchorSpec { active: true, corner: kgpui::AnchorCorner.TopLeft, fit: kgpui::AnchorFit.None, .. });
    assert(tl.x == 100 && tl.y == 80 && tl.w == 40 && tl.h == 20);
    let tr = kgpui::resolve_anchor(vp, kgpui::Point { 100, 80 }, kgpui::Size { 40, 20 },
        kgpui::AnchorSpec { active: true, corner: kgpui::AnchorCorner.TopRight, fit: kgpui::AnchorFit.None, .. });
    assert(tr.x == 60 && tr.y == 80);
    let bl = kgpui::resolve_anchor(vp, kgpui::Point { 100, 80 }, kgpui::Size { 40, 20 },
        kgpui::AnchorSpec { active: true, corner: kgpui::AnchorCorner.BottomLeft, fit: kgpui::AnchorFit.None, .. });
    assert(bl.x == 100 && bl.y == 60);
    let br = kgpui::resolve_anchor(vp, kgpui::Point { 100, 80 }, kgpui::Size { 40, 20 },
        kgpui::AnchorSpec { active: true, corner: kgpui::AnchorCorner.BottomRight, fit: kgpui::AnchorFit.None, .. });
    assert(br.x == 60 && br.y == 60);

    // Explicit point overrides origin, plus offset.
    let pt = kgpui::resolve_anchor(vp, kgpui::Point { 1, 2 }, kgpui::Size { 50, 30 },
        kgpui::AnchorSpec { active: true, has_point: true, point: kgpui::Point { 120, 90 }, offset_x: 5, offset_y: -10, fit: kgpui::AnchorFit.None, .. });
    assert(pt.x == 125 && pt.y == 80);

    // SwitchAxis flips cleanly across right & bottom viewport edges with margin.
    let flipped = kgpui::resolve_anchor(vp, kgpui::Point { 280, 205 }, kgpui::Size { 60, 40 },
        kgpui::AnchorSpec { active: true, corner: kgpui::AnchorCorner.TopLeft, margin: 8, fit: kgpui::AnchorFit.SwitchAxis, .. });
    assert(flipped.x == 220 && flipped.y == 165);

    // SwitchAxis flips right-aligned back to left-aligned when near left edge.
    let flip_back = kgpui::resolve_anchor(vp, kgpui::Point { 30, 40 }, kgpui::Size { 50, 30 },
        kgpui::AnchorSpec { active: true, corner: kgpui::AnchorCorner.BottomRight, margin: 8, fit: kgpui::AnchorFit.SwitchAxis, .. });
    assert(flip_back.x == 30 && flip_back.y == 40);

    // Clamp keeps primary corner side and clamps inside margin.
    let clamped = kgpui::resolve_anchor(vp, kgpui::Point { 280, 205 }, kgpui::Size { 60, 40 },
        kgpui::AnchorSpec { active: true, corner: kgpui::AnchorCorner.TopLeft, margin: 8, fit: kgpui::AnchorFit.Clamp, .. });
    assert(clamped.x == 242 && clamped.y == 172);

    // Oversized overlay pins leading edge to viewport origin.
    let big = kgpui::resolve_anchor(vp, kgpui::Point { 200, 150 }, kgpui::Size { 400, 260 },
        kgpui::AnchorSpec { active: true, margin: 12, fit: kgpui::AnchorFit.SwitchAxis, .. });
    assert(big.x == 10 && big.y == 20 && big.w == 400 && big.h == 260);

    // Margin larger than remaining slack centers within viewport without inverting bounds.
    let tight = kgpui::resolve_anchor(vp, kgpui::Point { 290, 210 }, kgpui::Size { 290, 190 },
        kgpui::AnchorSpec { active: true, margin: 40, fit: kgpui::AnchorFit.Clamp, .. });
    assert(tight.x == 15 && tight.y == 25);
}

fn test_deferred_priority_nesting_and_hiding() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let vp = kgpui::Rect { 0, 0, 320, 200 };
    let ok = ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex());
        let left = draft.child(root, kgpui::div(2).w(80).h(60).overflow_hidden());
        // Declared early with high priority 10.
        let p10 = draft.child(left, kgpui::div(10).deferred().with_priority(10).w(40).h(20));
        let p10_child = draft.child(p10, kgpui::div(11).w(10).h(10));
        // Priority 1 containing nested priority 5 and nested priority 0.
        let p1 = draft.child(left, kgpui::div(20).deferred(1).w(40).h(20));
        let p1_nested5 = draft.child(p1, kgpui::div(21).deferred(5).w(10).h(10));
        let p1_nested0 = draft.child(p1, kgpui::div(22).deferred(0).w(10).h(10));
        let p1_body = draft.child(p1, kgpui::div(23).w(10).h(10));
        // Two equal-priority 1 overlays to check declaration order stability.
        let p1_second = draft.child(left, kgpui::div(30).deferred(1).w(40).h(20));
        // Hidden parent with a deferred descendant: must never emit.
        var hidden_box = kgpui::div(40).w(20).h(20);
        hidden_box.hidden = true;
        let h_parent = draft.child(left, hidden_box);
        let h_def = draft.child(h_parent, kgpui::div(41).deferred(20).w(20).h(20));
        // Later base sibling.
        let right = draft.child(root, kgpui::div(3).w(100).h(60));
    };
    assert(ok);
    let ids = id_order(tree);
    // Expected order:
    // Base pass: 1, 2, 3
    // Pending: (10, p=10, s=0), (20, p=1, s=1), (30, p=1, s=2)
    // Pop 20 (p=1, s=1) -> emits 20, 23; pushes (21, p=5, s=3), (22, p=0, s=4)
    // Pop 22 (p=0, s=4) -> emits 22 (child of 20, emitted after 20 and before 30!)
    // Pop 30 (p=1, s=2) -> emits 30
    // Pop 21 (p=5, s=3) -> emits 21
    // Pop 10 (p=10, s=0) -> emits 10, 11
    // Hidden 40 & 41 omitted!
    let expected = [1, 2, 3, 20, 23, 22, 30, 21, 10, 11];
    assert(ids.len == expected.len);
    for i in expected.len { assert(ids[i] == expected[i]); }
    assert(!tree.in_layout(node_index(tree, 40)) && !tree.in_layout(node_index(tree, 41)));
    // Deferred overlay escapes left's 80x60 overflow_hidden clip.
    let p10_idx = node_index(tree, 10);
    assert(tree.nodes[p10_idx].mask == vp);
}

fn test_clip_escape_hit_outside_scroll_accessibility_and_borders() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let vp = kgpui::Rect { 0, 0, 240, 160 };
    let ok = ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex());
        let scroller = draft.child(root, kgpui::div(2).column().w(100).h(80).track_scroll().border_1().border_color(kgpui::rgb(0x444444)));
        let item1 = draft.child(scroller, kgpui::div(3).w(100).h(60));
        // Anchored deferred popup inside scrolled clipped item, extending past x=100!
        let popup = draft.child(item1,
            kgpui::div(4)
                .deferred(2)
                .anchored()
                .anchor_offset(80, 10)
                .snap_to_window_with_margin(8)
                .w(100)
                .h(50)
                .bg(kgpui::rgb(0x222222))
                .border_1()
                .border_color(kgpui::rgb(0x888888))
                .accessible(kgpui::Role.Menu)
                .on_click(40)
                .on_mouse_down_out(99),
            "", "Context Menu");
        let item2 = draft.child(scroller, kgpui::div(5).w(100).h(80));
        let sibling = draft.child(root, kgpui::div(6).w(140).h(160).bg(kgpui::rgb(0x111111)).on_click(60));
    };
    assert(ok);
    // Anchored deferred popup must NOT inflate scroller's scroll limit (60 + 80 - 80 = 60, border adds 2 -> 62).
    let sh = kgpui::scroll_handle(2);
    assert(sh.max_offset(tree).y == 62);
    let p_idx = node_index(tree, 4);
    let p_box = tree.nodes[p_idx].bounds;
    // item1 starts at (1, 1) due to 1px border; offset (80, 10) -> (81, 11), fits in 240x160 with margin 8.
    assert(p_box.x == 81 && p_box.y == 11 && p_box.w == 100 && p_box.h == 50);

    // Hit-test at (140, 30) is outside scroller (width 100) and over sibling (id=6),
    // yet deferred popup (id=4) must win!
    assert(tree.hit_target(kgpui::Point { 140, 30 }) == 4);

    // Click inside popup -> action 40, NO outside listener 99.
    var actions: i64[>..<] = [];
    var batch = kgpui::begin_input(state, kgpui::Point { -1, -1 }, actions);
    var outside_hits = 0;
    let moved = batch.route_element_input(tree, state, kgpui::WindowInput.Pointer { 140, 30, true, true }, [], actions) { listener, ev =>
        if listener == 99 { outside_hits++; }
        kgpui::EventReply { .. }
    };
    assert(outside_hits == 0);
    assert(actions.len == 1 && actions[0] == 4);
    assert(ui.element_action(tree, 4) == 40);

    // Click outside popup at (210, 100) -> fires on_mouse_down_out(99).
    let out_down = batch.route_element_input(tree, state, kgpui::WindowInput.Pointer { 210, 100, true, false }, [], actions) { listener, ev =>
        if listener == 99 { outside_hits++; }
        kgpui::EventReply { .. }
    };
    assert(outside_hits == 1);

    // Scrolling the parent shifts the parent-anchored popup and re-clamps to margin 8!
    assert(tree.scroll_at(20, 20, 40));
    let scrolled_box = tree.nodes[p_idx].bounds;
    // After scrolling down 40px: item1 y becomes 1 - 40 = -39; +10 = -29; SwitchAxis flips or clamps to margin 8.
    assert(scrolled_box.y >= 8 && scrolled_box.y + scrolled_box.h <= vp.h - 8);
    // Incremental scroll translation must match a fresh full layout_geometry pass bit-for-bit.
    var snap_bounds: kgpui::Rect[>..<] = [];
    var snap_masks:  kgpui::Rect[>..<] = [];
    for n in tree.nodes { snap_bounds.push(n.bounds); snap_masks.push(n.mask); }
    tree.layout_geometry(vp);
    for i in tree.nodes.len {
        assert(tree.nodes[i].bounds == snap_bounds[i] && tree.nodes[i].mask == snap_masks[i]);
    }
    // Also verify pin_to floating panel anchored to a scrolled item matches layout_geometry bit-for-bit.
    var ptree = kgpui::Tree { .. };
    let proot = ptree.add(-1, 1, kgpui::Style { flow: kgpui::Flow.Stack, .. });
    let pscroll = ptree.add(proot, 2, kgpui::Style { basis: 100, cross: 100, clip: true, scroll: true, .. });
    let pa = ptree.add(pscroll, 3, kgpui::Style { basis: 110, .. });
    let pb = ptree.add(pscroll, 4, kgpui::Style { basis: 110, .. });
    let ppanel = ptree.add(proot, 5, kgpui::Style { .. });
    ptree.interact(ppanel, true, true);
    let pchild = ptree.add(ppanel, 6, kgpui::Style { basis: 12, .. });
    assert(ptree.pin_to(ppanel, pa, 60, 24, 4));
    ptree.layout(vp);
    assert(ptree.scroll_at(20, 20, 30));
    var p_bounds: kgpui::Rect[>..<] = [];
    var p_masks:  kgpui::Rect[>..<] = [];
    for n in ptree.nodes { p_bounds.push(n.bounds); p_masks.push(n.mask); }
    ptree.layout_geometry(vp);
    for i in ptree.nodes.len {
        assert(ptree.nodes[i].bounds == p_bounds[i] && ptree.nodes[i].mask == p_masks[i]);
    }
    // Non-deferred fixed-point anchor inside scroll container propagates updated mask to children.
    var htree = kgpui::Tree { .. };
    let hroot = htree.add(-1, 1, kgpui::Style { basis: 100, cross: 100, clip: true, scroll: true, .. });
    let hbox = htree.add(hroot, 2, kgpui::Style { basis: 110, clip: true, .. });
    let hfixed = htree.add(hbox, 3, kgpui::Style { basis: 40, cross: 40, .. });
    assert(htree.set_anchor(hfixed, kgpui::AnchorSpec { active: true, has_point: true, point: kgpui::Point { 10, 50 }, .. }));
    let hchild = htree.add(hfixed, 4, kgpui::Style { basis: 20, cross: 20, .. });
    let hpad = htree.add(hroot, 5, kgpui::Style { basis: 110, .. });
    htree.layout(kgpui::Rect { 0, 0, 100, 100 });
    assert(htree.scroll_at(20, 20, 40));
    var h_bounds: kgpui::Rect[>..<] = [];
    var h_masks:  kgpui::Rect[>..<] = [];
    for n in htree.nodes { h_bounds.push(n.bounds); h_masks.push(n.mask); }
    htree.layout_geometry(kgpui::Rect { 0, 0, 100, 100 });
    for i in htree.nodes.len {
        assert(htree.nodes[i].bounds == h_bounds[i] && htree.nodes[i].mask == h_masks[i]);
    }

    // Accessibility exposes the deferred Menu with its unclipped window bounds even when parent scrolled offscreen!
    var snap = kgpui::Semantics { .. };
    assert(ui.describe_elements(tree, state, snap));
    var found_menu = false;
    for node in snap.nodes {
        if node.id == 4 {
            found_menu = true;
            assert(node.role == kgpui::Role.Menu);
            assert(node.bounds == scrolled_box);
        }
    }
    assert(found_menu);

    // Painting with borders succeeds without pending border imbalance.
    var scene = kgpui::Scene { .. };
    assert(ui.paint_elements(tree, state, scene));

    // Prepaint sees the final anchored bounds and unclipped visible rect of the deferred popup.
    var pass = kgpui::Prepaint { .. };
    var observed = kgpui::Rect { .. };
    let pre_ok = ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex());
        let trigger = draft.child(root, kgpui::div(2).w(60).h(30).on_children_prepainted(77));
        let pop = draft.child(trigger, kgpui::div(3).deferred(1).anchored().anchor_position(120, 40).w(50).h(25));
    };
    assert(pre_ok && ui.prepaint_elements(tree, pass) { listener, parent, children =>
        assert(listener == 77 && children.len == 1 && children[0].displayed);
        observed = children[0].visible;
        false
    });
    assert(observed == kgpui::Rect { 120, 40, 50, 25 });
}

fn test_focus_tab_and_scrollable_overlay_wheel() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let vp = kgpui::Rect { 0, 0, 200, 140 };
    let ok = ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).column());
        let page = draft.child(root, kgpui::div(2).column().w(200).h(140).track_scroll());
        let trigger = draft.child(page, kgpui::div(3).w(80).h(100).tab_index(1).on_click(3));
        // Scrollable deferred menu overlapping the scrollable page underneath.
        let menu = draft.child(trigger, kgpui::div(4).deferred(3).anchored().anchor_position(20, 20).column().w(100).h(60).track_scroll().tab_group());
        let m1 = draft.child(menu, kgpui::div(5).w(100).h(50).tab_index(2).on_click(5));
        let m2 = draft.child(menu, kgpui::div(6).w(100).h(50).tab_index(1).on_click(6));
        let spacer = draft.child(page, kgpui::div(7).w(200).h(120));
    };
    assert(ok);
    // Wheel over (50, 40) scrolls the deferred menu FIRST, leaving the underlying page untouched.
    assert(tree.scroll_at(50, 40, 20));
    assert(kgpui::scroll_handle(4).offset(tree).y == -20);
    assert(kgpui::scroll_handle(2).offset(tree).y == 0);
    // Tab traversal honors tab_index inside deferred tab_group and preserves logical contains_target.
    assert(kgpui::focus_handle(3).focus(tree, state));
    assert(tree.focus_next(state) && state.focus == 6);
    assert(tree.contains_target(3, 6));
    assert(tree.focus_next(state) && state.focus == 5);
}

fn test_modal_scope_and_validation_rollback() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let vp = kgpui::Rect { 0, 0, 200, 120 };
    let built = ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1, kgpui::Style { flow: kgpui::Flow.Stack, .. }));
        let page = draft.child(root, kgpui::div(2).w(200).h(120));
        let bg_tip = draft.child(page, kgpui::div(3).deferred(5).anchored().anchor_position(10, 10).w(60).h(30).on_click(3));
        var modal_el = kgpui::div(4).w(200).h(120);
        modal_el.hidden = true;
        let modal = draft.child(root, modal_el);
        let modal_btn = draft.child(modal, kgpui::div(5).w(60).h(30).on_click(5));
        let modal_pop = draft.child(modal, kgpui::div(6).deferred(1).anchored().anchor_position(20, 20).w(60).h(30).on_click(6));
    };
    assert(built && tree.hit_target(kgpui::Point { 25, 25 }) == 3);
    // Open modal scope: background deferred tooltip (id=3) becomes inactive, modal deferred popover (id=6) is active!
    let modal_idx = node_index(tree, 4);
    assert(tree.open_scope(state, modal_idx));
    assert(tree.hit_target(kgpui::Point { 25, 25 }) == 6);
    assert(tree.close_scope(state));
    assert(tree.hit_target(kgpui::Point { 25, 25 }) == 3);

    // Call-order independence for anchor_fit + snap_to_window_with_margin.
    let a1 = kgpui::div(10).anchored().snap_to_window_with_margin(12).anchor_fit(kgpui::AnchorFit.Clamp);
    let a2 = kgpui::div(10).anchored().anchor_fit(kgpui::AnchorFit.Clamp).snap_to_window_with_margin(12);
    assert(a1.anchor.margin == 12 && a2.anchor.margin == 12 && a1.anchor.fit == kgpui::AnchorFit.Clamp && a2.anchor.fit == kgpui::AnchorFit.Clamp);

    // Invalid inputs must fail and roll back cleanly without mutating the committed tree.
    let before_len = tree.nodes.len;
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).deferred());
    });
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).anchored());
    });
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1));
        let bad = draft.child(root, kgpui::div(2).deferred(-1));
    });
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1));
        let bad = draft.child(root, kgpui::div(2).snap_to_window_with_margin(-4));
    });
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1));
        let bad = draft.child(root, kgpui::div(2).anchor_position(0.0 / 0.0, 10));
    });
    assert(tree.nodes.len == before_len && tree.hit_target(kgpui::Point { 25, 25 }) == 3);
}

fn main() {
    test_resolve_anchor_math();
    test_deferred_priority_nesting_and_hiding();
    test_clip_escape_hit_outside_scroll_accessibility_and_borders();
    test_focus_tab_and_scrollable_overlay_wheel();
    test_modal_scope_and_validation_rollback();
    print("Deferred overlays, priority ordering, anchoring, clip escape, scroll, accessibility and rollback passed");
}

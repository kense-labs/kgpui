import kgpui from "..";
import std;
import math;
fn near(a: f32, b: f32) -> bool { abs(a - b) < 0.001 }
fn main() {
    asymmetric_scroll();
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var scene = kgpui::Scene { .. };
    let view = kgpui::Rect { 0, 0, 300, 160 };
    for axis in 2 {
        for rev in 2 {
            for span in 100..231 {
                let area = if axis == 0 { kgpui::Rect { 0, 0, span, 80 } } else { kgpui::Rect { 0, 0, 80, span } };
                let built = ui.render_elements(tree, state, area) { draft =>
                    var parent = kgpui::div(1).flex().gap(4).items_center().p(3).border_1();
                    if axis == 0 && rev == 1 { parent = parent.flex_row_reverse(); }
                    if axis == 1 { parent = if rev == 1 { parent.flex_col_reverse() } else { parent.flex_col() }; }
                    let root = draft.child(-1, parent);
                    let a = draft.child(root, kgpui::div(2).square(20).flex_none());
                    let b = draft.child(root, kgpui::div(3).square(200).flex_1().min_w(0).min_h(0));
                    let c = draft.child(root, kgpui::div(4).square(10).flex_1());
                };
                assert(built);
                let a = tree.nodes[1].bounds;
                let b = tree.nodes[2].bounds;
                let c = tree.nodes[3].bounds;
                let free = (span - 36) * 0.5;
                assert(near(if axis == 0 { b.w } else { b.h }, free));
                assert(near(if axis == 0 { c.w } else { c.h }, free));
                assert(near(if axis == 0 { a.x } else { a.y }, if rev == 0 { 4 } else { span - 24 }));
                assert(near(if axis == 0 { a.y } else { a.x }, 30));
            }
        }
    }
    let box = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex_col().flex().pl(12).pr(8).pt(6).pb(14).border_l_2().border_b_1().border_color(kgpui::gray(0)).overflow_hidden());
        let first = draft.child(root, kgpui::div(2).w_full().h(kgpui::px(40)).flex_none());
        let second = draft.child(root, kgpui::div(3).size_full().on_click(7).bg(kgpui::white()));
    };
    assert(box);
    let first = tree.nodes[1].bounds;
    assert(first.x == 14 && first.y == 6 && first.w == 278 && first.h == 40);
    assert(tree.nodes[2].bounds.h == 139 && tree.nodes[2].bounds.y == 46);
    assert(tree.hit_target(kgpui::Point { 15, 158 }) == 3 && tree.hit_target(kgpui::Point { 15, 159 }) == 0);
    assert(ui.paint_elements(tree, state, scene));
    assert(tree.nodes[2].mask.y == 0 && tree.nodes[2].mask.h == 159);
    assert(scene.commands.len == 2);
    let paint = scene.commands[0];
    assert(scene.commands[1].clip == view);
    assert(paint.clip.y == 46 && paint.clip.h == 113);
    let transparent = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, kgpui::div(1).p(3).border_2().overflow_hidden());
        let a = draft.child(root, kgpui::div(2).square(400).on_click(1));
    };
    assert(transparent && tree.nodes[1].bounds.x == 5 && tree.nodes[1].mask.w == 300);
    assert(tree.hit_target(kgpui::Point { 299, 159 }) == 2);
    let limits = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex_row().justify_between());
        let a = draft.child(root, kgpui::div(2).w(100).h(0).flex_1().max_w(50));
        let b = draft.child(root, kgpui::div(3).flex_1().h_full().max_h(70));
        let c = draft.child(root, kgpui::div(4).w(100).max_w(0).h(20));
    };
    assert(limits && tree.nodes[1].bounds.w == 50 && tree.nodes[1].bounds.h == 0);
    assert(tree.nodes[2].bounds.w == 250 && tree.nodes[2].bounds.h == 70 && tree.nodes[3].bounds.w == 0);
    let shrink = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex());
        let a = draft.child(root, kgpui::div(2).w(200).px(50).flex_initial());
        let b = draft.child(root, kgpui::div(3).w(200).flex_auto());
    };
    assert(shrink && near(tree.nodes[1].bounds.w, 166.66667) && near(tree.nodes[2].bounds.w, 133.33333));
    for bad in [kgpui::div(1).pl(-1).border_2(), kgpui::div(1).w(-1), kgpui::div(1).min_w(-1), kgpui::div(1).min_h(8).max_h(4), kgpui::div(1).flex_shrink(-1)] {
        let result = ui.render_elements(tree, state, view) { draft => let root = draft.child(-1, bad); };
        assert(!result && tree.nodes.len == 3);
    }
    print("Flex directions, zero basis, physical constraints, weighted shrink, padding and clip passed");
}
fn asymmetric_scroll() {
    for row in [false, true] {
        for rtl in [false, true] {
            for reverse in [false, true] {
                var tree = kgpui::Tree { .. };
                var ui = kgpui::Elements { .. };
                var state = kgpui::State { .. };
                let h = kgpui::scroll_handle(7);
                let view = kgpui::Rect { 0, 0, 120, 120 };
                let built = ui.render_elements(tree, state, view) { draft =>
                    let flow = if row { kgpui::Flow.Row } else { kgpui::Flow.Column };
                    let root = draft.child(-1, kgpui::div(7, kgpui::Style { rtl: rtl, flow: flow, reverse: reverse, .. }).pl(4).pr(14).pt(12).pb(6).border_1().gap(5).track_scroll(h));
                    for i in 6 {
                        let child = draft.child(root, kgpui::div(10 + i, kgpui::Style { basis: 30, .. }).on_click(1).overflow_hidden());
                        let inner = draft.child(child, kgpui::div(20 + i).size_full());
                    }
                };
                assert(built);
                let rect = h.bounds(tree);
                assert(rect.x == 5 && rect.y == 13 && rect.w == 100 && rect.h == 100);
                assert(h.scroll_to_item(tree, 4) && tree.flush_scroll());
                let sign: f32 = if reverse != (row && rtl) { 1 } else { -1 };
                let pos = h.offset(tree);
                assert((if row { pos.x } else { pos.y }) == 70 * sign && h.top_item(tree) == 2);
                let mask = tree.nodes[10].mask;
                tree.layout(view);
                let fresh = tree.nodes[10].mask;
                assert(mask.x == fresh.x && mask.y == fresh.y && mask.w == fresh.w && mask.h == fresh.h);
                assert(mask.w > 0 && mask.h > 0 && tree.hit_target(kgpui::Point { mask.x + 1, mask.y + 1 }) == 14);
            }
        }
    }
}

import kgpui from "..";
import std;
import math;
fn edge(i: i64) -> kgpui::Length {
    if i % 5 == 0 { return kgpui::Length.Auto; }
    if i % 5 == 1 { return kgpui::px(-5); }
    if i % 5 == 2 { return kgpui::percent(0.125); }
    if i % 5 == 3 { return kgpui::px(7); }
    kgpui::px(0)
}
fn main() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    examples();
    // Unrounded Taffy 0.15.1 border boxes, grouped by direction and wrap.
    // Each digest covers 512 viewports with three children. The second
    // pass varies both logical and flex-relative alignment overrides.
    let expected = [
        1746349660, 1143961800, 1202668388, 1164019385,
        1202668388, 1143961800, 1746349660, 1164019385,
        65105624, 564679803, 1619811756, 299659337,
        1619811756, 72431306, 65105624, 1954894487,
        1919315169, 611706143, 1326537654, 346685677,
        1326537654, 25404966, 1919315169, 1907868147,
        801813247, 1604338462, 154647438, 1396403291,
        1348427015, 650634392, 1995592824, 442699221,
        1652057716, 611059990, 1108376444, 631117575,
        1680413228, 517952149, 76610853, 538009734,
        954438161, 191238175, 361660646, 2073701356,
        1841126865, 598650568, 286420733, 333630102,
        1471137917, 1371323401, 878360402, 1106302935,
        210342974, 1566048989, 803120489, 1301028523,
        314533218, 306945046, 1814851056, 99009875,
        1573859349, 217488105, 73541511, 9552934,
    ];
    for run in 64 {
        let mode = run % 32;
        var hash = 1;
        for seed in 512 {
            let area = kgpui::Rect { 0, 0, 40 + seed * 43 % 167, 27 + seed * 29 % 114 };
            let built = ui.render_elements(tree, state, area) { draft =>
                var e = kgpui::div(1).gap(3).p(3).items_center().justify_center();
                e.style.rtl = mode % 8 >= 4;
                if mode % 4 == 0 { e = e.flex_row(); }
                if mode % 4 == 1 { e = e.flex_col(); }
                if mode % 4 == 2 { e = e.flex_row_reverse(); }
                if mode % 4 == 3 { e = e.flex_col_reverse(); }
                if mode / 8 == 1 { e = e.flex_wrap(); }
                if mode / 8 == 2 { e = e.flex_wrap_reverse(); }
                if run >= 32 {
                    if seed % 7 == 6 { e = e.content_evenly(); }
                    if seed % 7 == 5 { e = e.content_between(); }
                    if seed % 7 == 4 { e = e.content_around(); }
                    if seed % 7 == 3 { e = e.content_stretch(); }
                    if seed % 7 == 2 { e = e.content_center(); }
                    if seed % 7 == 1 { e = e.content_end(); }
                    if seed % 7 == 0 { e = e.content_start(); }
                    if seed % 3 == 2 { e = e.justify_center(); }
                    if seed % 3 == 1 { e = e.justify_end(); }
                    if seed % 3 == 0 { e = e.justify_start(); }
                }
                let root = draft.child(-1, e);
                for i in 3 {
                    let k = seed * (2 * i + 1) + i * 43;
                    var node = kgpui::div(i + 2).flex_none().w(12 + k % 37).h(9 + k % 27).ml(edge(k)).mr(edge(k / 5)).mt(edge(k / 25)).mb(edge(k / 125));
                    if run >= 32 {
                        if k % 7 == 6 { node = node.self_auto(); }
                        if k % 7 == 5 { node = node.self_stretch(); }
                        if k % 7 == 4 { node = node.self_center(); }
                        if k % 7 == 3 { node = node.self_flex_end(); }
                        if k % 7 == 2 { node = node.self_flex_start(); }
                        if k % 7 == 1 { node = node.self_end(); }
                        if k % 7 == 0 { node = node.self_start(); }
                    }
                    if mode >= 24 && i == 1 { node = node.absolute().left(4).right(2).top(1).bottom(6); }
                    let child = draft.child(root, node);
                }
            };
            assert(built);
            for i in 1..4 {
                let r = tree.nodes[i].bounds;
                for x in [r.x, r.y, r.w, r.h] {
                    hash = (hash * 65537 + (round(x * 384) as i64) + 1000000) % 2147483647;
                }
            }
        }
        if hash != expected[run] { print("Margin layout mismatch in group ", run); }
        assert(hash == expected[run]);
    }
    print("98304 Taffy margin and alignment reference boxes passed");
}
fn examples() {
    let all = kgpui::div(10).m(8).m_auto().style.margin;
    assert(all.auto_count(true) == 2 && all.auto_count(false) == 2);
    let pair = kgpui::div(10).m(8).mx_auto().mt_auto().style.margin;
    assert(pair.auto_count(true) == 2 && pair.top.automatic() && pair.bottom.resolve(0) == 8);
    let edges = kgpui::div(10).m_auto().mx(6).my(-3).style.margin;
    assert(edges.margins(100) == kgpui::Sides { 6, 6, -3, -3 });
    let custom = kgpui::div(10, kgpui::Style { align_content: kgpui::Justify.Start, .. }).flex_wrap();
    let start = match custom.style.align_content { Start => true, _ => false };
    assert(start);
    let text = kgpui::div(10).text_size(14).text_left().size(36).left(7);
    assert(text.font_size == 14 && text.alignment == kgpui::TextAlign.Left);
    assert(text.sizing.width.resolve(0) == 36 && text.style.offsets.left.resolve(0) == 7);

    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let area = kgpui::Rect { 0, 0, 200, 140 };
    let built = ui.render_elements(tree, state, area) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex().p(4).gap(4).items_start());
        let first = draft.child(root, kgpui::div(2).size(24).m_auto().mx(0).my_auto().ml(8).flex_none());
        let right = draft.child(root, kgpui::div(3).size(kgpui::percent(0.25)).m(5).ml_auto().mr(4).my(kgpui::percent(0.125)).on_click(42));
        let overlay = draft.child(root, kgpui::div(4).absolute().inset_x(5).inset_y(10).size(20).mx_auto().mt_auto().mb(4).on_click(90));
    };
    assert(built);
    assert(tree.nodes[1].bounds == kgpui::Rect { 12, 58, 24, 24 });
    assert(tree.nodes[2].bounds == kgpui::Rect { 144, 28, 48, 33 });
    assert(tree.nodes[3].bounds == kgpui::Rect { 90, 106, 20, 20 });
    assert(tree.hit_target(kgpui::Point { 143, 28 }) == 0 && tree.hit_target(kgpui::Point { 144, 28 }) == 3);
    assert(tree.hit_target(kgpui::Point { 109, 125 }) == 4 && tree.hit_target(kgpui::Point { 110, 125 }) == 0);
    let reset = kgpui::div(9).size(10).w_auto().h_auto().m_auto().mr_auto().mb_auto().mt(0).ml(-2);
    assert(reset.sizing.width.automatic() && reset.sizing.height.automatic());
    let margin = reset.style.margin;
    assert(margin.right.automatic() && margin.bottom.automatic() && !margin.top.automatic() && margin.left.resolve(5) == -2);
    let second = ui.render_elements(tree, state, area) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex_wrap().content_start().content_normal().flex_row());
        let a = draft.child(root, kgpui::div(2).w(100).h(20).flex_none().self_center());
        let b = draft.child(root, kgpui::div(3).w(120).h(40).flex_none().self_center());
        let c = draft.child(root, kgpui::div(4).absolute().inset(4).size(10).size_auto().margin(kgpui::Margin { left: kgpui::px(3), .. }));
    };
    assert(second && tree.nodes[1].bounds.y == 20 && tree.nodes[2].bounds.y == 80);
    assert(tree.nodes[3].bounds == kgpui::Rect { 7, 4, 189, 132 });
}

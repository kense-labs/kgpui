import kgpui from "..";
import std;

fn main() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let vp = kgpui::Rect { 0, 0, 300, 180 };

    // 1) Named group shadowing, group_hover/active/focus/drag_over, invisible/visible, grid, decorations, canvas.
    let built = ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).column());
        // Outer "card" group with an inner "card" group to verify nearest-ancestor shadowing.
        let outer = draft.child(root, kgpui::div(2).group("card").flex().w(240).h(60).on_drop(1, 90));
        let outer_badge = draft.child(outer,
            kgpui::div(3)
                .w(60)
                .h(60)
                .bg(kgpui::rgb(0x111111))
                .group_hover("card", kgpui::rgb(0x224466))
                .group_active("card", kgpui::rgb(0x336699))
                .group_focus("card", kgpui::rgb(0x4488cc))
                .group_drag_over("card", kgpui::rgb(0x55aaee), 1));
        let inner = draft.child(outer, kgpui::div(4).group("card").flex().w(120).h(60).track_focus());
        let inner_badge = draft.child(inner,
            kgpui::div(5)
                .w(60)
                .h(60)
                .bg(kgpui::rgb(0x111111))
                .group_hover("card", kgpui::rgb(0xaa2222))
                .group_focus("card", kgpui::rgb(0x22aa22)));

        // Visibility: invisible keeps layout slot (60px), skips hit-test & paint; visible() child opts back in.
        let row = draft.child(root, kgpui::div(6).flex().w(240).h(40));
        let ghost = draft.child(row, kgpui::div(7).invisible().w(60).h(40).bg(kgpui::rgb(0xff0000)).on_click(7));
        let visible_inside = draft.child(ghost, kgpui::div(8).visible().w(30).h(20).bg(kgpui::rgb(0x00ff00)).on_click(8));
        let after_ghost = draft.child(row, kgpui::div(9).w(60).h(40).bg(kgpui::rgb(0x0000ff)).on_click(9));

        // Grid + underline/line_through + canvas.
        let grid = draft.child(root, kgpui::div(10).grid(3, 30).w(240).h(60));
        let span2 = draft.child(grid, kgpui::div(11).col_span(2).underline().text_color(kgpui::white()), "Link");
        let struck = draft.child(grid, kgpui::div(12).line_through().text_color(kgpui::white()), "Old");
        let plot = draft.child(grid, kgpui::canvas(13, 77).col_span(3));
    };
    assert(built);

    // Nearest-ancestor group resolution.
    let ob_idx = tree.ids.get(3);
    let ib_idx = tree.ids.get(5);
    guard ob_idx && ib_idx else { assert(false); return; }
    let card_tag = kgpui::group_tag("card");
    assert(tree.nodes[tree.group_ancestor(ob_idx, card_tag)].id == 2);
    assert(tree.nodes[tree.group_ancestor(ib_idx, card_tag)].id == 4);

    // Invisible preserves sibling x == 60, suppresses hit on id=7, allows visible child id=8.
    let g_idx = tree.ids.get(7);
    let a_idx = tree.ids.get(9);
    guard g_idx && a_idx else { assert(false); return; }
    assert(tree.nodes[g_idx].bounds.w == 60 && tree.nodes[a_idx].bounds.x == 60);
    assert(tree.hit_target(kgpui::Point { 45, 70 }) == 0);
    assert(tree.hit_target(kgpui::Point { 10, 70 }) == 8);
    assert(tree.hit_target(kgpui::Point { 80, 70 }) == 9);

    // Accessibility skips invisible id=7 but still exposes visible child id=8.
    var sem = kgpui::Semantics { .. };
    assert(ui.describe_elements(tree, state, sem));
    var saw7 = false;
    var saw8 = false;
    for node in sem.nodes {
        if node.id == 7 { saw7 = true; }
        if node.id == 8 { saw8 = true; }
    }
    assert(!saw7 && saw8);

    // Declarative grid geometry: 3 columns over 240px -> 80px/col; span2 -> 160px wide, struck at x=160.
    let s2_idx = tree.ids.get(11);
    let st_idx = tree.ids.get(12);
    let pl_idx = tree.ids.get(13);
    guard s2_idx && st_idx && pl_idx else { assert(false); return; }
    assert(tree.nodes[s2_idx].bounds.w == 160 && tree.nodes[st_idx].bounds.x == 160 && tree.nodes[st_idx].bounds.w == 80);
    assert(tree.nodes[pl_idx].bounds.y == 130 && tree.nodes[pl_idx].bounds.w == 240);
    assert(ui.element_canvas_tag(pl_idx) == 77);

    // Paint checks: hover outer (id=2) activates outer_badge group_hover (0x224466) but NOT inner_badge!
    state.hover = 2;
    var scene = kgpui::Scene { .. };
    var canvas_seen = 0;
    assert(ui.paint_elements_with(tree, state, scene) { c, idx, n =>
        if ui.element_canvas_tag(idx) == 77 {
            canvas_seen++;
            c.draw(n.mask, n.bounds, kgpui::rgb(0xabcdef).ink, kgpui::Paint.Fill { 0 });
        }
        true
    });
    assert(canvas_seen == 1);
    // Verify underline/line_through emitted fill line commands (h == 1) and invisible id=7 painted nothing.
    var line_cmds = 0;
    var saw_outer_hover = false;
    var saw_inner_hover = false;
    for cmd in scene.commands {
        if cmd.rect.h == 1 { line_cmds++; }
        if cmd.ink == kgpui::rgb(0x224466).ink { saw_outer_hover = true; }
        if cmd.ink == kgpui::rgb(0xaa2222).ink { saw_inner_hover = true; }
    }
    assert(line_cmds == 2 && saw_outer_hover && !saw_inner_hover);

    // Invalid group name or negative canvas tag rejects cleanly.
    let before = tree.nodes.len;
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).group(""));
    });
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1));
        let bad = draft.child(root, kgpui::canvas(2, -1));
    });
    assert(tree.nodes.len == before);

    print("Named group styling, visibility, text decorations, grid builders and canvas element passed");
}

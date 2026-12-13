import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;

struct Theme { bg: u32, accent: u32 }

fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("EnterpriseE2E", 200, 120, true));
    defer host.close(images);

    var app = kgpui::App<i64> { .. };
    let win = app.open_window(1);
    var map = kgpui::Keymap { .. };
    assert(map.bind_keys([kgpui::Key { 83, 1 }], 500, "Editor"));
    var contexts = kgpui::KeyContexts { .. };
    var router = kgpui::KeyRouter { .. };
    var drag = kgpui::DragSession { .. };
    var theme = kgpui::GlobalCell<Theme> { value: Theme { 0xf8fafc, 0x2563eb }, .. };
    let _ = theme.observe_global(app, win, 1);

    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    var show_pop = true;
    var saved = false;
    var dropped = false;

    let render = fn(h: desktop::Host&, t: kgpui::Tree&, u: kgpui::Elements&, th: Theme, pop_on: bool, is_saved: bool, is_dropped: bool) -> bool {
        h.render_view(t, u) { draft =>
            let root = draft.child(-1, kgpui::div(1).flex().bg(kgpui::rgb(th.bg)));
            let sidebar = draft.child(root, kgpui::div(2).column().w(60).h(120).overflow_hidden().bg(kgpui::rgb(0x1e293b)));
            let card = draft.child(sidebar, kgpui::div(3).group("item").w(60).h(60).bg(kgpui::rgb(0x334155)).on_drag(1, 42, 10));
            let dot = draft.child(card, kgpui::div(4).w(20).h(20).bg(kgpui::rgb(0x64748b)).group_hover("item", kgpui::rgb(th.accent)));
            if pop_on {
                let pop = draft.child(card,
                    kgpui::div(5)
                        .deferred(5)
                        .anchored()
                        .anchor_position(40, 10)
                        .snap_to_window_with_margin(4)
                        .w(80)
                        .h(40)
                        .bg(kgpui::rgb(0xdc2626))
                        .on_mouse_down_out(99));
            }
            let main_col = draft.child(root, kgpui::div(6).column().w(140).h(120));
            let editor = draft.child(main_col,
                kgpui::div(7)
                    .w(140)
                    .h(60)
                    .track_focus()
                    .bg(if is_saved { kgpui::rgb(0x16a34a) } else if is_dropped { kgpui::rgb(0x0ea5e9) } else { kgpui::rgb(th.bg) })
                    .drag_over(kgpui::rgb(th.accent), 1)
                    .on_drop(1, 20)
                    .on_action(500, 501));
            assert(draft.key_context(editor, "Editor"));
            let plot = draft.child(main_col, kgpui::canvas(8, 77).w(140).h(60));
        }
    };

    let paint_and_read = fn(h: desktop::Host&, t: kgpui::Tree&, u: kgpui::Elements&, sc: kgpui::Scene&, im: desktop::Images&, dr: kgpui::DragSession, hover_override: i64) -> u8[>..<] {
        assert(h.begin_frame(t, []));
        if hover_override > 0 { h.state.hover = hover_override; }
        assert(u.paint_elements_with(t, h.state, sc, 1, dr) { c, idx, n =>
            if u.element_canvas_tag(idx) == 77 {
                c.draw(n.mask, n.bounds, kgpui::rgb(0x9333ea).ink, kgpui::Paint.Fill { 0 });
            }
            true
        });
        assert(h.finish_frame(sc, im));
        gfx::read_pixels(gfx::screen())
    };

    // Frame 1: Deferred red overlay escapes sidebar x=60; canvas is purple; root/editor is light.
    assert(render(host, tree, ui, theme.read_global(), show_pop, saved, dropped));
    let px1 = paint_and_read(host, tree, ui, scene, images, drag, 0);
    let pop_off = (30 * 200 + 90) * 4;
    let ed_off = (30 * 200 + 160) * 4;
    let can_off = (90 * 200 + 130) * 4;
    let dot_off = (10 * 200 + 10) * 4;
    assert(px1[pop_off] == 0xdc && px1[pop_off + 1] == 0x26 && px1[pop_off + 2] == 0x26);
    assert(px1[ed_off] == 0xf8 && px1[ed_off + 1] == 0xfa && px1[ed_off + 2] == 0xfc);
    assert(px1[can_off] == 0x93 && px1[can_off + 1] == 0x33 && px1[can_off + 2] == 0xea);

    // Frame 2: Outside click dismisses popup; hover card triggers group_hover on dot; active drag turns editor drag_over blue!
    var actions: i64[>..<]        = [];
    var replay:  kgpui::Key[>..<] = [];
    var batch = kgpui::begin_input(host.state, kgpui::Point { -1, -1 }, actions);
    let _ = batch.route_element_actions(tree, host.state, kgpui::WindowInput.Pointer { 160, 30, true, false }, [], actions, app, win, router, map, contexts, replay, 10, 999) { sig =>
        match sig {
            Event e => { if e.listener == 99 { show_pop = false; } kgpui::EventReply { .. } },
            _ => kgpui::EventReply { .. },
        }
    };
    assert(!show_pop);
    assert(render(host, tree, ui, theme.read_global(), show_pop, saved, dropped));
    let _ = drag.step_drag(tree, kgpui::WindowInput.Pointer { 20, 40, true, false }) { tid, s => tid != s.source_id };
    let _ = drag.step_drag(tree, kgpui::WindowInput.Pointer { 160, 30, false, false }) { tid, s => tid != s.source_id };
    assert(drag.phase == kgpui::DragPhase.Active && drag.over_id == 7);
    let px2 = paint_and_read(host, tree, ui, scene, images, drag, 3);
    assert(px2[dot_off] == 0x25 && px2[dot_off + 1] == 0x63 && px2[dot_off + 2] == 0xeb);
    assert(px2[ed_off] == 0x25 && px2[ed_off + 1] == 0x63 && px2[ed_off + 2] == 0xeb);

    // Frame 3: Complete drop + trigger Ctrl+S via Editor key_context -> green saved editor!
    let ev = drag.step_drag(tree, kgpui::WindowInput.Pointer { 160, 30, false, true }) { tid, s => tid != s.source_id };
    match ev { Dropped d => { dropped = true; }, _ => { assert(false); } }
    assert(kgpui::focus_handle(7).focus(tree, host.state));
    let _ = batch.route_element_actions(tree, host.state, kgpui::WindowInput.Key { 83, 1, true, false, false, false, false }, [], actions, app, win, router, map, contexts, replay, 20, 999) { sig =>
        match sig {
            Action a => { if a.handler == 501 { saved = true; } kgpui::EventReply { stop: true, redraw: true, .. } },
            _ => kgpui::EventReply { .. },
        }
    };
    assert(dropped && saved);
    assert(app.set_window_appearance(win, kgpui::WindowAppearance.Dark));
    assert(theme.update_global(app) { t => t.bg = 0x0f172a; true });
    assert(render(host, tree, ui, theme.read_global(), show_pop, saved, dropped));
    let px3 = paint_and_read(host, tree, ui, scene, images, drag, 0);
    assert(px3[ed_off] == 0x16 && px3[ed_off + 1] == 0xa3 && px3[ed_off + 2] == 0x4a);

    print("Enterprise full-stack Metal GPU E2E passed");
}

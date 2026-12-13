import kgpui from "..";
import std;

struct WorkbenchTheme { dark: bool, bg: u32, surface: u32, accent: u32 }

fn main() {
    var app = kgpui::App<i64> { .. };
    var tree = kgpui::Tree { .. };
    var keymap = kgpui::Keymap { .. };
    var contexts = kgpui::KeyContexts { .. };
    var router = kgpui::KeyRouter { .. };
    var drv = kgpui::TestDriver { .. };
    assert(drv.open_test_driver(app, 400, 260, 1));
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    var sem = kgpui::Semantics { .. };
    var prepaint = kgpui::Prepaint { .. };

    // Keyed component state + reactive GlobalCell<WorkbenchTheme> + keymap with chord.
    var toggles = kgpui::KeyedState<bool> { .. };
    var store = kgpui::Store<bool> { .. };
    var menu_open = kgpui::Entity<bool> { .. };
    var theme = kgpui::GlobalCell<WorkbenchTheme> { value: WorkbenchTheme { false, 0xf8fafc, 0xe2e8f0, 0x2563eb }, .. };
    let theme_tok = theme.observe_global(app, drv.window, 1);
    assert(theme_tok > 0);
    assert(keymap.bind_keys([kgpui::Key { 71, 0 }, kgpui::Key { 71, 0 }], 500, "Workbench > Editor"));

    var saved = false;
    var dropped_item = 0;
    var outside_closed = 0;
    var canvas_drawn = 0;
    var prepaint_seen = false;

    let build = fn(
        d:        kgpui::TestDriver&,
        tr:       kgpui::Tree&,
        u:        kgpui::Elements&,
        ks:       kgpui::KeyedState<bool>&,
        st:       kgpui::Store<bool>&,
        tok:      kgpui::Entity<bool>&,
        th:       WorkbenchTheme,
        is_saved: bool,
    ) -> bool {
        ks.state_frame(st, 1) { items, values =>
            u.render_elements(tr, d.state, d.viewport) { draft =>
                let root = draft.child(-1, kgpui::div(1).flex().bg(kgpui::rgb(th.bg)));
                assert(draft.key_context(root, "Workbench"));

                // Clipped scrollable sidebar containing a draggable card and a deferred anchored popover!
                let sidebar = draft.child(root, kgpui::div(2).column().w(120).h(260).overflow_hidden().track_scroll().bg(kgpui::rgb(th.surface)).on_children_prepainted(88));
                tok = draft.use_keyed_state(items, values, sidebar, "menu_open") { id => true };
                let cur_open = values.read(tok);
                let show_menu: bool = if cur_open { cur_open } else { false };

                let card = draft.child(sidebar, kgpui::div(3).group("row").flex().w(120).h(50).on_drag(1, 901, 10));
                let badge = draft.child(card, kgpui::div(4).w(40).h(50).bg(kgpui::rgb(0x64748b)).group_hover("row", kgpui::rgb(th.accent)));
                let ghost = draft.child(card, kgpui::div(5).invisible().w(40).h(50).bg(kgpui::rgb(0xef4444)));
                let label_cell = draft.child(card, kgpui::div(6).w(40).h(50).underline().text_color(kgpui::white()), "Doc");

                if show_menu {
                    let pop = draft.child(card,
                        kgpui::div(7)
                            .deferred(5)
                            .anchored()
                            .anchor_position(90, 20)
                            .snap_to_window_with_margin(8)
                            .w(120)
                            .h(60)
                            .bg(kgpui::rgb(0x1e293b))
                            .accessible(kgpui::Role.Menu)
                            .on_click(70)
                            .on_mouse_down_out(71),
                        "", "Quick Actions");
                }

                // Main pane: grid with Editor (key_context + on_action), drop folder, StyledText link, and Canvas!
                let main_pane = draft.child(root, kgpui::div(10).grid(2, 130).w(280).h(260));
                let editor = draft.child(main_pane,
                    kgpui::div(11)
                        .track_focus()
                        .tab_index(1)
                        .bg(if is_saved { kgpui::rgb(0x16a34a) } else { kgpui::rgb(0x334155) })
                        .on_action(500, 5001));
                assert(draft.key_context(editor, "Editor"));

                let folder = draft.child(main_pane,
                    kgpui::div(12)
                        .tab_index(2)
                        .track_focus()
                        .bg(kgpui::rgb(0x475569))
                        .drag_over(kgpui::rgb(th.accent), 1)
                        .on_drop(1, 120));

                let rich = draft.child(main_pane, kgpui::div(13).text_color(kgpui::white()), "Read docs!");
                assert(draft.styled_text(rich, [
                    kgpui::TextHighlight { 5, 9, kgpui::HighlightStyle { has_color: true, color: kgpui::rgb(th.accent).ink, underline: true, tag: 33, .. } },
                ]));
                let spark = draft.child(main_pane, kgpui::canvas(14, 777));
            }
        }
    };

    assert(build(drv, tree, ui, toggles, store, menu_open, theme.read_global(), saved));

    // 1) Prepaint observes children inside clipped sidebar.
    assert(ui.prepaint_elements(tree, prepaint) { listener, parent, children =>
        if listener == 88 && children.len == 1 { prepaint_seen = true; }
        false
    } && prepaint_seen);

    // 2) Deferred popup escapes sidebar clip (x=120) and wins hit-test over editor at (150, 40)!
    assert(tree.hit_target(kgpui::Point { 150, 40 }) == 7);

    // 3) InteractiveText hit-test on "docs" inside rich cell (x=120..260, y=130..260; "Read "=120..162, "docs"=162..195.6).
    assert(ui.hit_interactive_text(tree, 13, kgpui::Point { 140, 150 }) == 0);
    assert(ui.hit_interactive_text(tree, 13, kgpui::Point { 175, 150 }) == 33);
    assert(ui.hit_interactive_text(tree, 13, kgpui::Point { 210, 150 }) == 0);

    // 4) Clicking outside deferred popup fires on_mouse_down_out(71), closing menu via keyed state!
    let _ = drv.simulate_click(app, tree, keymap, contexts, router, 300, 100) { sig =>
        match sig {
            Event e => {
                if e.listener == 71 { outside_closed++; }
                kgpui::EventReply { .. }
            },
            _ => kgpui::EventReply { .. },
        }
    };
    assert(outside_closed == 1);
    assert(store.change(menu_open) { v => v = false; });
    assert(build(drv, tree, ui, toggles, store, menu_open, theme.read_global(), saved));
    assert(tree.hit_target(kgpui::Point { 150, 40 }) == 11);

    // 5) Multi-stroke key chord "g g" in Editor context dispatches action 500 -> handler 5001!
    assert(kgpui::focus_handle(11).focus(tree, drv.state));
    let _ = drv.simulate_key(app, tree, keymap, contexts, router, 71) { sig => kgpui::EventReply { .. } };
    let _ = drv.advance_ms(50);
    let _ = drv.simulate_key(app, tree, keymap, contexts, router, 71) { sig =>
        match sig {
            Action a => {
                if a.action == 500 && a.handler == 5001 { saved = true; }
                kgpui::EventReply { stop: true, redraw: true, .. }
            },
            _ => kgpui::EventReply { .. },
        }
    };
    assert(saved);

    // 6) In-app Drag & Drop card (id=3) -> folder (id=12 at x=260..400, y=0..130)!
    let drop_ev = drv.simulate_drag(tree, kgpui::Point { 20, 25 }, kgpui::Point { 320, 60 }) { tid, s => tid != s.source_id };
    match drop_ev {
        Dropped d => { dropped_item = d.payload; assert(d.target_id == 12 && d.handler == 120); },
        _ => { assert(false); },
    }
    assert(dropped_item == 901);

    // 7) Reactive GlobalCell + WindowAppearance toggle + coalesced delivery.
    assert(app.set_window_appearance(drv.window, kgpui::WindowAppearance.Dark));
    assert(theme.update_global(app) { t => t.dark = true; t.bg = 0x0f172a; t.surface = 0x1e293b; true });
    var theme_updates = 0;
    let _ = theme.deliver_global(app) { o, tag, val, rev, tok => theme_updates++; };
    assert(theme_updates == 1);

    // 8) Next-frame callback + final paint (with canvas) + full accessibility snapshot + focus blur.
    let cb = app.on_next_frame(drv.window, fn(c: kgpui::FrameContext) -> kgpui::FrameEffect {
        kgpui::FrameEffect { action: 800, .. }
    });
    assert(cb > 0);
    var frame_fired = 0;
    let _ = app.run_frame_callbacks(drv.window, drv.now_ms) { cur, ev =>
        if ev.effect.action == 800 { frame_fired++; }
    };
    assert(frame_fired == 1);

    assert(build(drv, tree, ui, toggles, store, menu_open, theme.read_global(), saved));
    assert(ui.paint_elements_with(tree, drv.state, scene, 1, drv.drag) { c, idx, n =>
        if ui.element_canvas_tag(idx) == 777 {
            canvas_drawn++;
            c.draw(n.mask, n.bounds, kgpui::rgb(0x9333ea).ink, kgpui::Paint.Fill { 0 });
        }
        true
    });
    assert(canvas_drawn == 1 && ui.describe_elements(tree, drv.state, sem) && sem.nodes.len > 0);
    let _ = drv.simulate_move(app, tree, keymap, contexts, router, 40, 40) { sig => kgpui::EventReply { .. } };
    assert(kgpui::focus_handle(11).blur(drv.state) && drv.state.focus == 0);
    toggles.release_state(store);

    print("Enterprise full-stack workbench E2E (10 GPUI subsystems integrated) passed");
}

import kgpui from "..";
import kgpui.browser;
import math;
import os;
import std;

struct WebTheme { dark: bool, bg: u32, surface: u32, accent: u32 }

struct Counters {
    menu_open:      kgpui::Entity<bool>,
    saved:          bool,
    dropped_item:   i64,
    outside_closed: i64,
    rich_clicks:    i64,
    stale_rejected: i64,
    show_img:       bool,
    scroll_y:       i64,
    files_dropped:  i64,
    clip_stale:     i64,
    touch_count:    i64,
    pinch_x100:     i64,
    rot_deg:        i64,
    transparent:    bool,
}

fn split_fields(line: const u8[:], starts: i64[>..<]&, ends: i64[>..<]&) {
    starts.clear();
    ends.clear();
    var i = 0;
    while i < line.len {
        while i < line.len && line[i] == 32 { i++; }
        if i >= line.len { break; }
        starts.push(i);
        while i < line.len && line[i] != 32 { i++; }
        ends.push(i);
    }
}

fn parse_num(tok: const u8[:]) -> i64 {
    var buf: u8[>..] = [];
    buf.append(tok);
    let n, ok = parse_int(buf);
    assert(ok);
    n
}

fn parse_real(tok: const u8[:]) -> f32 {
    var buf: u8[>..] = [];
    buf.append(tok);
    let v, ok = parse_flt(buf);
    assert(ok && is_finite(v));
    v as f32
}

fn rebuild(
    drv:     kgpui::TestDriver&,
    tree:    kgpui::Tree&,
    ui:      kgpui::Elements&,
    toggles: kgpui::KeyedState<bool>&,
    store:   kgpui::Store<bool>&,
    theme:   kgpui::GlobalCell<WebTheme>&,
    plat:    browser::Platform&,
    st:      Counters&,
) -> bool {
    let th = theme.read_global();
    let is_saved = st.saved;
    let dropped = st.dropped_item;
    let is_transparent = st.transparent;
    drv.viewport = plat.viewport;
    toggles.state_frame(store, 1) { items, values =>
        ui.render_elements(tree, drv.state, drv.viewport) { draft =>
            if is_transparent {
                let root = draft.child(-1, kgpui::div(1).flex());
                let dot = draft.child(root, kgpui::div(2).w(40).h(40).bg(kgpui::rgb(0xef4444)));
            } else {
                let root = draft.child(-1, kgpui::div(1).flex().bg(kgpui::rgb(th.bg)));
                assert(draft.key_context(root, "Workbench"));

                let sidebar = draft.child(root, kgpui::div(2).column().w(120).h(drv.viewport.h).overflow_hidden().bg(kgpui::rgb(th.surface)));
                st.menu_open = draft.use_keyed_state(items, values, sidebar, "menu_open") { id => true };
                let cur_open = values.read(st.menu_open);
                let show_menu: bool = if cur_open { cur_open } else { false };

                let card = draft.child(sidebar,
                    kgpui::div(3)
                        .group("row")
                        .flex()
                        .w(120)
                        .h(50)
                        .cursor_style(kgpui::CursorStyle.OpenHand)
                        .on_drag(1, 901, 10));
                let badge = draft.child(card, kgpui::div(4).w(40).h(50).bg(kgpui::rgb(0x64748b)).group_hover("row", kgpui::rgb(th.accent)));
                let ghost = draft.child(card, kgpui::div(5).invisible().w(40).h(50).bg(kgpui::rgb(0xef4444)));
                let lbl = draft.child(card, kgpui::div(6).w(40).h(50).underline().text_color(kgpui::rgb(0x0f172a)), "Doc");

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
                            .shadow_sm()
                            .accessible(kgpui::Role.Menu)
                            .on_click(70)
                            .on_mouse_down_out(71),
                        "", "Quick Actions");
                }

                let theme_btn = draft.child(sidebar,
                    kgpui::div(15)
                        .w(120)
                        .h(40)
                        .bg(kgpui::rgb(0x0ea5e9))
                        .cursor_style(kgpui::CursorStyle.PointingHand)
                        .on_click(150),
                    "", if th.dark { "Light Theme" } else { "Dark Theme" });

                let main_w = if drv.viewport.w > 120 { drv.viewport.w - 120 } else { 120 };
                let main_pane = draft.child(root, kgpui::div(10).grid(2, 130).w(main_w).h(drv.viewport.h));
                let editor = draft.child(main_pane,
                    kgpui::div(11)
                        .track_focus()
                        .tab_index(1)
                        .cursor_style(kgpui::CursorStyle.IBeam)
                        .bg(if is_saved { kgpui::rgb(0x16a34a) } else { kgpui::rgb(0x334155) })
                        .on_action(500, 5001));
                assert(draft.key_context(editor, "Editor"));

                let folder = draft.child(main_pane,
                    kgpui::div(12)
                        .tab_index(2)
                        .track_focus()
                        .bg(if dropped == 901 { kgpui::rgb(0xf59e0b) } else { kgpui::rgb(0x475569) })
                        .drag_over(kgpui::rgb(th.accent), 1)
                        .on_drop(1, 120));

                let rich = draft.child(main_pane, kgpui::div(13).bg(kgpui::rgb(0x1e293b)).text_color(kgpui::white()), "Read docs!");
                assert(draft.styled_text(rich, [
                    kgpui::TextHighlight { 5, 9, kgpui::HighlightStyle { has_color: true, color: kgpui::rgb(th.accent).ink, underline: true, tag: 33, .. } },
                ]));

                let spark = draft.child(main_pane, kgpui::canvas(14, 777));
            }
        }
    }
}

fn set_dark_theme(theme: kgpui::GlobalCell<WebTheme>&, app: kgpui::App<i64>&, win: kgpui::Entity<kgpui::Window>, plat: browser::Platform&, dark: bool) {
    plat.set_appearance(dark);
    let _ = app.set_window_appearance(win, plat.appearance);
    assert(theme.update_global(app) { t =>
        t.dark = dark;
        t.bg = if dark { 0x0f172a } else { 0xf8fafc };
        t.surface = if dark { 0x1e293b } else { 0xe2e8f0 };
        true
    });
    let _ = theme.deliver_global(app) { o, tag, val, rev, tok => };
}

fn emit_frame(
    drv:    kgpui::TestDriver&,
    tree:   kgpui::Tree&,
    ui:     kgpui::Elements&,
    scene:  kgpui::Scene&,
    sem:    kgpui::Semantics&,
    ax:     browser::Accessibility&,
    html:   u8[>..<]&,
    theme:  kgpui::GlobalCell<WebTheme>&,
    plat:   browser::Platform&,
    editor: kgpui::Editor&,
    st:     Counters&,
) {
    let img_on = st.show_img;
    assert(ui.paint_elements_with(tree, drv.state, scene, plat.scale, drv.drag) { c, idx, n =>
        if ui.element_canvas_tag(idx) == 777 {
            c.draw(n.mask, kgpui::Rect { n.bounds.x + 4, n.bounds.y + 4, 132, 18 }, kgpui::rgb(0x2563eb).ink, kgpui::Paint.Gradient { kgpui::rgb(0x10b981).ink, false });
            c.draw(n.mask, kgpui::Rect { n.bounds.x + 8, n.bounds.y + 30, 24, 24 }, kgpui::Color { 0, 200, 83 }, kgpui::Paint.Ellipse);
            c.draw(n.mask, kgpui::Rect { n.bounds.x + 40, n.bounds.y + 30, 20, 24 }, kgpui::Color { 248, 250, 252 }, kgpui::Paint.Line { 2 });
            c.path(n.mask, kgpui::Rect { n.bounds.x + 84, n.bounds.y + 26, 32, 32 }, kgpui::Color { 56, 189, 248 },
                [kgpui::Point { 0, -12 }, kgpui::Point { 12, 0 }, kgpui::Point { 0, 12 }], 3, 1);
            if img_on {
                let px: u8[16] = [
                    255, 0, 255, 255, 255, 0, 255, 255,
                    255, 0, 255, 255, 255, 0, 255, 255,
                ];
                assert(c.image_rgba(n.mask, kgpui::Rect { n.bounds.x + 8, n.bounds.y + 70, 24, 24 }, 42, 1, 2, 2, px));
            }
            c.draw(n.mask, kgpui::Rect { n.bounds.x + 40, n.bounds.y + 70, 24, 24 }, kgpui::Color { 255, 255, 255 }, kgpui::Paint.Asset { 9, 2 });
            c.commands.push(kgpui::Command { n.mask, kgpui::Rect { n.bounds.x + 72, n.bounds.y + 70, 24, 24 }, kgpui::Color { 255, 0, 0 }, kgpui::Paint.Fill { 4 }, 0.5 });
            c.label(n.mask, kgpui::Rect { n.bounds.x + 8, n.bounds.y + 102, 120, 20 }, kgpui::Color { 248, 250, 252 }, "WASM Ellipsis Label Long", 12, true, true, false, 600);
        }
        true
    });
    assert(ui.describe_elements(tree, drv.state, sem) && ax.publish(sem, html));
    let th = theme.read_global();
    print("STATE ", if th.dark { 1 } else { 0 }, " ", if st.saved { 1 } else { 0 }, " ", st.dropped_item, " ", st.outside_closed, " ", st.rich_clicks, " ", st.stale_rejected, " ", drv.state.focus, " ", ax.epoch);
    print("PLAT ", plat.physical_width(), " ", plat.physical_height(), " ", st.scroll_y, " ", st.files_dropped, " ", plat.clipboard_seq, " ", st.clip_stale, " ", st.touch_count, " ", st.pinch_x100, " ", st.rot_deg, " ", if editor.composing { 1 } else { 0 });
    print("TEXT ", browser::encode(editor.text));
    print("CLIP ", browser::encode(plat.clipboard_text));
    print("ARIA ", browser::encode(html));
    browser::emit_cursor(plat.cursor);
    browser::emit_ime_rect(kgpui::Rect { 132, 24, 12, 20 }, plat.viewport);
    var bin: u8[>..] = [];
    assert(browser::encode_scene_binary(scene, bin));
    print("BIN ", browser::encode(bin));
    browser::present(scene);
    print("END");
}

fn apply_line(
    line:     const u8[:],
    starts:   i64[>..<]&,
    ends:     i64[>..<]&,
    app:      kgpui::App<i64>&,
    tree:     kgpui::Tree&,
    keymap:   kgpui::Keymap&,
    contexts: kgpui::KeyContexts&,
    router:   kgpui::KeyRouter&,
    drv:      kgpui::TestDriver&,
    ui:       kgpui::Elements&,
    sem:      kgpui::Semantics&,
    ax:       browser::Accessibility&,
    dom_act:  i64[>..<]&,
    store:    kgpui::Store<bool>&,
    theme:    kgpui::GlobalCell<WebTheme>&,
    plat:     browser::Platform&,
    touches:  kgpui::Touches&,
    editor:   kgpui::Editor&,
    scratch:  u8[>..<]&,
    st:       Counters&,
) -> bool {
    split_fields(line, starts, ends);
    if starts.len == 0 { return false; }
    let cmd = line[starts[0]..ends[0]];
    if cmd == "move" && starts.len == 3 {
        let x = parse_num(line[starts[1]..ends[1]]) as f32;
        let y = parse_num(line[starts[2]..ends[2]]) as f32;
        let _ = drv.simulate_move(app, tree, keymap, contexts, router, x, y) { sig => kgpui::EventReply { .. } };
        let _ = drv.drag.step_drag(tree, kgpui::WindowInput.Pointer { x, y, false, false }) { tid, s => tid != s.source_id };
        plat.cursor = tree.cursor_at(x, y);
        return true;
    }
    if cmd == "down" && starts.len == 3 {
        let x = parse_num(line[starts[1]..ends[1]]) as f32;
        let y = parse_num(line[starts[2]..ends[2]]) as f32;
        if ui.hit_interactive_text(tree, 13, kgpui::Point { x, y }) == 33 { st.rich_clicks++; }
        var close_pop = false;
        let _ = drv.send_input(app, tree, keymap, contexts, router, kgpui::WindowInput.Pointer { x, y, true, false }) { sig =>
            match sig {
                Event e => {
                    if e.listener == 71 { close_pop = true; }
                    kgpui::EventReply { .. }
                },
                _ => kgpui::EventReply { .. },
            }
        };
        plat.sync_ime_focus(drv.state.focus, editor);
        if close_pop {
            st.outside_closed++;
            assert(store.change(st.menu_open) { v => v = false; });
        }
        if tree.hit_target(kgpui::Point { x, y }) == 15 { set_dark_theme(theme, app, drv.window, plat, !theme.read_global().dark); }
        let _ = drv.drag.step_drag(tree, kgpui::WindowInput.Pointer { x, y, true, false }) { tid, s => tid != s.source_id };
        plat.cursor = tree.cursor_at(x, y);
        return true;
    }
    if cmd == "up" && starts.len == 3 {
        let x = parse_num(line[starts[1]..ends[1]]) as f32;
        let y = parse_num(line[starts[2]..ends[2]]) as f32;
        let _ = drv.send_input(app, tree, keymap, contexts, router, kgpui::WindowInput.Pointer { x, y, false, true }) { sig => kgpui::EventReply { .. } };
        let ev = drv.drag.step_drag(tree, kgpui::WindowInput.Pointer { x, y, false, true }) { tid, s => tid != s.source_id };
        match ev {
            Dropped drp => { if drp.target_id == 12 && drp.handler == 120 { st.dropped_item = drp.payload; } },
            _ => {},
        }
        return true;
    }
    if cmd == "wheel" && starts.len == 4 {
        let dy = parse_num(line[starts[3]..ends[3]]);
        st.scroll_y = max(0, st.scroll_y + dy);
        return true;
    }
    if cmd == "key" && starts.len == 2 {
        let code = parse_num(line[starts[1]..ends[1]]);
        let _ = drv.advance_ms(40);
        let _ = drv.simulate_key(app, tree, keymap, contexts, router, code) { sig =>
            match sig {
                Action a => {
                    if a.action == 500 && a.handler == 5001 { st.saved = true; }
                    kgpui::EventReply { stop: true, redraw: true, .. }
                },
                _ => kgpui::EventReply { .. },
            }
        };
        return true;
    }
    if cmd == "dom" && starts.len >= 5 {
        let payload = line[starts[1]..];
        if !ax.receive(sem, payload) {
            st.stale_rejected++;
        } else {
            dom_act.clear();
            let n = ax.drain(sem, drv.state, dom_act);
            if n > 0 {
                for id in dom_act {
                    if ui.element_action(tree, id) == 150 { set_dark_theme(theme, app, drv.window, plat, !theme.read_global().dark); }
                }
            }
        }
        return true;
    }
    if cmd == "resize" && starts.len == 4 {
        let w = parse_real(line[starts[1]..ends[1]]);
        let h = parse_real(line[starts[2]..ends[2]]);
        let sc = parse_real(line[starts[3]..ends[3]]);
        return plat.set_viewport(w, h, sc);
    }
    if cmd == "appearance" && starts.len == 2 {
        let dark = parse_num(line[starts[1]..ends[1]]) != 0;
        set_dark_theme(theme, app, drv.window, plat, dark);
        return true;
    }
    if cmd == "motion" && starts.len == 2 {
        plat.set_reduced_motion(parse_num(line[starts[1]..ends[1]]) != 0);
        return true;
    }
    if cmd == "focus" && starts.len == 2 {
        plat.set_focus(parse_num(line[starts[1]..ends[1]]) != 0, touches, drv.state, editor);
        return true;
    }
    if cmd == "ime_start" && starts.len == 2 {
        let fid = parse_num(line[starts[1]..ends[1]]);
        let _ = plat.ime_start(fid, drv.state.focus, editor);
        return true;
    }
    if cmd == "ime_preedit" && starts.len == 3 {
        let fid = parse_num(line[starts[1]..ends[1]]);
        if browser::decode_field(line[starts[2]..ends[2]], scratch) {
            let _ = plat.ime_preedit(fid, drv.state.focus, scratch, editor);
        }
        return true;
    }
    if cmd == "ime_commit" && starts.len == 3 {
        let fid = parse_num(line[starts[1]..ends[1]]);
        if browser::decode_field(line[starts[2]..ends[2]], scratch) {
            let _ = plat.ime_commit(fid, drv.state.focus, scratch, editor);
        }
        return true;
    }
    if cmd == "ime_cancel" {
        let _ = plat.ime_cancel(editor);
        return true;
    }
    if cmd == "clip_read" && starts.len == 3 {
        let seq = parse_num(line[starts[1]..ends[1]]);
        if !browser::decode_field(line[starts[2]..ends[2]], scratch) || !plat.receive_clipboard(seq, scratch) {
            st.clip_stale++;
        }
        return true;
    }
    if cmd == "clip_write" && starts.len == 2 {
        if browser::decode_field(line[starts[1]..ends[1]], scratch) {
            assert(plat.write_clipboard(scratch));
        }
        return true;
    }
    if cmd == "file_enter" && starts.len == 3 {
        let x = parse_num(line[starts[1]..ends[1]]) as f32;
        let y = parse_num(line[starts[2]..ends[2]]) as f32;
        let target = tree.hit_target(kgpui::Point { x, y });
        let _ = plat.file_enter(x, y, max(0, target));
        return true;
    }
    if cmd == "file_move" && starts.len == 3 {
        let x = parse_num(line[starts[1]..ends[1]]) as f32;
        let y = parse_num(line[starts[2]..ends[2]]) as f32;
        let target = tree.hit_target(kgpui::Point { x, y });
        let _ = plat.file_move(x, y, max(0, target));
        return true;
    }
    if cmd == "file_leave" {
        let _ = plat.file_leave();
        return true;
    }
    if cmd == "file_drop" && starts.len >= 4 {
        let x = parse_num(line[starts[1]..ends[1]]) as f32;
        let y = parse_num(line[starts[2]..ends[2]]) as f32;
        let count = parse_num(line[starts[3]..ends[3]]);
        let target = tree.hit_target(kgpui::Point { x, y });
        if plat.file_drop_begin(x, y, max(1, target)) {
            for i in count {
                if 4 + i < starts.len && browser::decode_field(line[starts[4 + i]..ends[4 + i]], scratch) {
                    let _ = plat.file_drop_push(scratch);
                }
            }
            st.files_dropped += plat.file_drop_finish();
        }
        return true;
    }
    if cmd == "touch" && starts.len == 5 {
        let kind = line[starts[1]..ends[1]];
        let finger = parse_num(line[starts[2]..ends[2]]) as u64;
        let x = parse_num(line[starts[3]..ends[3]]) as f32;
        let y = parse_num(line[starts[4]..ends[4]]) as f32;
        let phase = if kind == "begin" { kgpui::TouchPhase.Begin } else if kind == "move" { kgpui::TouchPhase.Move } else if kind == "end" { kgpui::TouchPhase.End } else { kgpui::TouchPhase.Cancel };
        let ch = browser::touch_event(touches, tree, drv.state, phase, finger, x, y);
        st.touch_count = ch.count;
        if ch.accepted && ch.count >= 2 {
            st.pinch_x100 = floor(ch.scale * 100 + 0.5) as i64;
            st.rot_deg = floor(ch.rotation * 180 / 3.14159265 + 0.5) as i64;
        }
        return true;
    }
    if cmd == "hideimg" {
        st.show_img = false;
        return true;
    }
    if cmd == "transparent" {
        st.transparent = true;
        return true;
    }
    false
}

fn main() {
    let argv = args();
    if argv.len == 2 && argv[1] == "measure" {
        print("MEASURE Hello");
        var reply: u8[>..] = [];
        assert(read_line(reply));
        let width = parse_num(reply);
        print("MEASURED ", width);
        return;
    }

    var app = kgpui::App<i64> { .. };
    var tree = kgpui::Tree { .. };
    var keymap = kgpui::Keymap { .. };
    var contexts = kgpui::KeyContexts { .. };
    var router = kgpui::KeyRouter { .. };
    var drv = kgpui::TestDriver { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    var sem = kgpui::Semantics { .. };
    var ax = browser::Accessibility { window: 9, .. };
    var plat = browser::Platform { .. };
    var touches = kgpui::Touches { .. };
    var editor = kgpui::Editor { .. };
    var html:    u8[>..<]  = [];
    var dom_act: i64[>..<] = [];
    var scratch: u8[>..<]  = [];
    var toggles = kgpui::KeyedState<bool> { .. };
    var store = kgpui::Store<bool> { .. };
    var theme = kgpui::GlobalCell<WebTheme> { value: WebTheme { false, 0xf8fafc, 0xe2e8f0, 0x2563eb }, .. };
    var starts: i64[>..<] = [];
    var ends:   i64[>..<] = [];
    var st = Counters { show_img: true, pinch_x100: 100, .. };

    assert(plat.init_platform(400, 260, 1));
    assert(editor.load_text(""));
    assert(drv.open_test_driver(app, 400, 260, 1));
    assert(theme.observe_global(app, drv.window, 1) > 0);
    assert(keymap.bind_keys([kgpui::Key { 71, 0 }, kgpui::Key { 71, 0 }], 500, "Workbench > Editor"));
    assert(rebuild(drv, tree, ui, toggles, store, theme, plat, st));

    if argv.len == 2 && argv[1] == "stream" {
        emit_frame(drv, tree, ui, scene, sem, ax, html, theme, plat, editor, st);
        loop {
            var line: u8[>..] = [];
            if !read_line(line) { break; }
            if line.len == 0 { continue; }
            assert(apply_line(line, starts, ends, app, tree, keymap, contexts, router, drv, ui, sem, ax, dom_act, store, theme, plat, touches, editor, scratch, st));
            assert(rebuild(drv, tree, ui, toggles, store, theme, plat, st));
            emit_frame(drv, tree, ui, scene, sem, ax, html, theme, plat, editor, st);
        }
    } else {
        for i in 1..argv.len {
            if i == 1 {
                assert(ui.describe_elements(tree, drv.state, sem) && ax.publish(sem, html));
            }
            assert(apply_line(argv[i], starts, ends, app, tree, keymap, contexts, router, drv, ui, sem, ax, dom_act, store, theme, plat, touches, editor, scratch, st));
            assert(rebuild(drv, tree, ui, toggles, store, theme, plat, st));
            if i + 1 < argv.len {
                assert(ui.describe_elements(tree, drv.state, sem) && ax.publish(sem, html));
            }
        }
        emit_frame(drv, tree, ui, scene, sem, ax, html, theme, plat, editor, st);
    }
    toggles.release_state(store);
}

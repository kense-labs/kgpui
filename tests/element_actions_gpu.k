import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;

fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("ElementActions", 120, 80, true));
    defer host.close(images);

    var app = kgpui::App<i64> { .. };
    let win = app.open_window(1);
    var map = kgpui::Keymap { .. };
    // Ctrl+S (scancode 83, mod 1) -> action 50 only in Editor context.
    assert(map.bind_keys([kgpui::Key { 83, 1 }], 50, "Editor"));

    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    var contexts = kgpui::KeyContexts { .. };
    var router = kgpui::KeyRouter { .. };
    var saved = false;

    for step in 2 {
        let built = host.render_view(tree, ui) { draft =>
            let root = draft.child(-1, kgpui::div(1).flex());
            let ed = draft.child(root,
                kgpui::div(2)
                    .w(60)
                    .h(80)
                    .track_focus()
                    .bg(if saved { kgpui::rgb(0x16a34a) } else { kgpui::rgb(0x1e293b) })
                    .on_action(50, 501));
            assert(draft.key_context(ed, "Editor"));
            let side = draft.child(root, kgpui::div(3).w(60).h(80).track_focus().bg(kgpui::rgb(0x334155)));
            assert(draft.key_context(side, "Sidebar"));
        };
        assert(built && host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene) && host.finish_frame(scene, images));

        let px = gfx::read_pixels(gfx::screen());
        let off = (40 * 120 + 30) * 4;
        if step == 0 {
            assert(px[off] == 0x1e && px[off + 1] == 0x29 && px[off + 2] == 0x3b);
            var actions: i64[>..<]        = [];
            var replay:  kgpui::Key[>..<] = [];
            var batch = kgpui::begin_input(host.state, kgpui::Point { -1, -1 }, actions);
            // Focus Sidebar first: Ctrl+S must NOT trigger Editor Save.
            assert(kgpui::focus_handle(3).focus(tree, host.state));
            let _ = batch.route_element_actions(tree, host.state, kgpui::WindowInput.Key { 83, 1, true, false, false, false, false }, [], actions, app, win, router, map, contexts, replay, 10, 999) { sig =>
                match sig {
                    Action a => {
                        if a.handler == 501 { saved = true; }
                        kgpui::EventReply { stop: true, redraw: true, .. }
                    },
                    _ => kgpui::EventReply { .. },
                }
            };
            assert(!saved);
            // Now focus Editor: Ctrl+S dispatches action 50 to handler 501!
            assert(kgpui::focus_handle(2).focus(tree, host.state));
            let _ = batch.route_element_actions(tree, host.state, kgpui::WindowInput.Key { 83, 1, true, false, false, false, false }, [], actions, app, win, router, map, contexts, replay, 20, 999) { sig =>
                match sig {
                    Action a => {
                        if a.handler == 501 { saved = true; }
                        kgpui::EventReply { stop: true, redraw: true, .. }
                    },
                    _ => kgpui::EventReply { .. },
                }
            };
            assert(saved);
        } else {
            assert(px[off] == 0x16 && px[off + 1] == 0xa3 && px[off + 2] == 0x4a);
        }
    }
    print("Element key_context and on_action GPU pixel verification passed");
}

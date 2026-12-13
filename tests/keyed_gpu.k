import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("State", 160, 100, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    var semantics = kgpui::Semantics { .. };
    var toggles = kgpui::KeyedState<bool> { .. };
    var store = kgpui::Store<bool> { .. };
    var views: i64[>..<] = [];
    var tokens = [kgpui::Entity<bool> { .. }; 2];
    var initialized = 0;
    for frame in 5 {
        let order = if frame >= 3 { [1, 0] } else { [0, 1] };
        let built = toggles.state_frame(store, 9) { items, values =>
            host.render_view(tree, ui) { draft =>
                let root = draft.child(-1, kgpui::div(1).flex());
                for key in order {
                    let panel = draft.child(root, draft.keyed(root, "panel", key).w(80));
                    let token = draft.use_keyed_state(items, values, panel, "enabled") { id => initialized++; false };
                    tokens[key] = token;
                    let value = values.read(token);
                    guard value else { abort("Missing state"); }
                    let enabled: bool = value;
                    let button = draft.keyed(panel, "enabled").size_full().on_click(10 + key)
                        .accessible(kgpui::Role.Switch, if enabled { 1 } else { 0 }).bg(kgpui::rgb(if enabled { 0xeeeeee } else { 0x222222 }));
                    let child = draft.child(panel, button, "", if enabled { "On" } else { "Off" });
                }
            }
        };
        assert(built && initialized == 2);
        if frame == 1 || frame == 2 { gfx::inject_mouse(30, 30, gfx::MOUSE_LEFT, frame == 1); }
        assert(host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene) && host.finish_frame(scene, images));
        assert(ui.describe_elements(tree, host.state, semantics));
        let pixels = gfx::read_pixels(gfx::screen());
        for i in 2 {
            let x = 30 + i * 80;
            let id = tree.hit_target(kgpui::Point { x, 30 });
            assert(semantics.semantic_hit(x, 30).id == id);
            let on = frame >= 3 && order[i] == 0;
            assert(semantics.nodes[1 + i].checked == (if on { 1 } else { 0 }));
            assert(pixels[(30 * 160 + x) * 4] == (if on { 238 } else { 34 }));
        }
        if frame == 2 {
            assert(host.actions.len == 1);
            let index = ui.element_action(tree, host.actions[0]) - 10;
            assert(index == 0);
            let updated = store.change(tokens[index]) { value => value = !value; };
            store.flush(views);
            assert(updated && views == [9]);
        }
    }
    print("Native toggles retained independent state and GPU colors across reorder");
}

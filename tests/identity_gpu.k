import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Scoped IDs", 160, 100, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    var semantics = kgpui::Semantics { .. };
    var ids = [0; 2];
    var clicks: i64[>..<] = [];
    for frame in 6 {
        let reverse = frame >= 2 && frame < 5;
        let order = if reverse { [1, 0] } else { [0, 1] };
        let built = host.render_view(tree, ui) { draft =>
            let root = draft.child(-1, draft.keyed(-1, "Workspace").flex());
            let added = draft.children(root, order) { group, p, index, key =>
                let panel = group.child(p, group.keyed(p, "panel", key).w(80));
                let button = group.keyed(panel, "save").size_full().on_click(10 + key).on_click_event(20 + key)
                    .bg(kgpui::rgb(if key == 0 { 0x222222 } else { 0x888888 }));
                if frame == 0 { ids[key] = button.id; }
                assert(button.id == ids[key]);
                let item = group.child(panel, button, "", "Save");
            };
            assert(added);
        };
        assert(built && ids[0] != ids[1]);
        if frame >= 1 && frame <= 4 { gfx::inject_mouse(30, 30, gfx::MOUSE_LEFT, frame % 2 == 1); }
        let open = host.begin_element_frame(tree) { listener, event =>
            clicks.push(listener);
            kgpui::EventReply { .. }
        };
        assert(open && ui.paint_elements(tree, host.state, scene) && host.finish_frame(scene, images));
        assert(ui.describe_elements(tree, host.state, semantics));
        let pixels = gfx::read_pixels(gfx::screen());
        for i in 2 {
            let x = 30 + i * 80;
            assert(pixels[(30 * 160 + x) * 4] == (if order[i] == 0 { 34 } else { 136 }));
            assert(tree.hit_target(kgpui::Point { x, 30 }) == ids[order[i]]);
            assert(semantics.semantic_hit(x, 30).id == ids[order[i]]);
        }
        if frame == 1 { assert(host.state.capture == ids[0]); }
        if frame == 2 { assert(semantics.focus == ids[0] && host.state.capture == 0 && clicks.len == 0); }
        if frame == 4 { assert(host.actions == [ids[1]] && ui.element_action(tree, ids[1]) == 11); }
        else { assert(host.actions.len == 0); }
        if frame >= 3 { assert(semantics.focus == ids[1]); }
    }
    assert(clicks == [21]);
    print("Native same-name controls preserved identity through mid-press reorder and GPU readback");
}

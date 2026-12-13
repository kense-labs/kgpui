import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Conditional commands", 160, 120, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    var semantics = kgpui::Semantics { .. };
    var clicks: i64[>..<] = [];
    for frame in 6 {
        let show = frame < 2 || frame >= 5;
        let built = host.render_view(tree, ui) { draft =>
            let root = draft.child(-1, kgpui::div(1).flex().bg(kgpui::white()));
            let ok = draft.children(root, [2, 3]) { row, parent, i, id =>
                let visible = row.when(parent, i == 1 || show) { body, p =>
                    let item = kgpui::div(id).size(60).on_click(10 + id).on_click_event(20 + id)
                        .bg(kgpui::rgb(0x666666)).when(i == 0) { node => node.bg(kgpui::rgb(0x222222)) };
                    let child = body.child(p, item, "", if i == 0 { "Cancel" } else { "Save" });
                };
                assert(visible);
            };
            assert(ok);
        };
        assert(built);
        if frame >= 1 && frame <= 4 { gfx::inject_mouse(30, 30, gfx::MOUSE_LEFT, frame % 2 == 1); }
        let open = host.begin_element_frame(tree) { listener, event =>
            clicks.push(listener);
            kgpui::EventReply { .. }
        };
        assert(open && ui.paint_elements(tree, host.state, scene));
        assert(ui.describe_elements(tree, host.state, semantics));
        assert(host.finish_frame(scene, images));
        let pixels = gfx::read_pixels(gfx::screen());
        let first = if show { 2 } else { 3 };
        assert(pixels[(30 * 160 + 30) * 4] == (if show { 34 } else { 102 }));
        assert(pixels[(30 * 160 + 90) * 4] == (if show { 102 } else { 255 }));
        assert(tree.hit_target(kgpui::Point { 30, 30 }) == first && semantics.semantic_hit(30, 30).id == first);
        if frame == 1 { assert(host.state.focus == 2 && host.state.capture == 2); }
        if frame == 2 { assert(host.state.focus == 0 && host.state.capture == 0 && clicks.len == 0); }
        if frame == 4 { assert(host.actions == [3] && ui.element_action(tree, 3) == 13); }
        else { assert(host.actions.len == 0); }
        if frame >= 3 { assert(semantics.focus == 3); }
    }
    assert(clicks == [23]);
    print("Removal during a native press cancelled the click and retained focus after reinsertion");
}

import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Listeners", 160, 120, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    let built = host.render_view(tree, ui) { draft =>
        let root = draft.child(-1, kgpui::div(1).bg(kgpui::white()));
        let button = draft.child(root, kgpui::div(2).absolute().inset(10).on_click(42).on_key_down(11).on_focus_in(12).active(kgpui::rgb(0x224466)).hover(kgpui::rgb(0x446688)));
        let icon = draft.child(button, kgpui::div(3).absolute().inset_left(10).top(10).square(50).on_mouse_down(kgpui::PointerButton.Primary, 13).on_mouse_up(kgpui::PointerButton.Primary, 14).cursor_pointer());
    };
    assert(built);
    var trace: i64[>..<] = [];
    for frame in 4 {
        if frame == 1 || frame == 2 { gfx::inject_mouse(32, 32, gfx::MOUSE_LEFT, frame == 1); }
        if frame == 3 { assert(gfx::inject_key("Tab", true) && gfx::inject_key("Tab", false)); }
        let open = host.begin_element_frame(tree) { id, e =>
            trace.push(id);
            if id == 13 || id == 14 { assert(e.current == 3 && e.hit == 3 && e.clicks >= 1); }
            if id == 11 { assert(e.code == gfx::scancode("Tab") && e.current == 2); }
            kgpui::EventReply { prevent: id == 11, action: if id == 11 { 99 } else { 0 }, .. }
        };
        assert(open && ui.paint_elements(tree, host.state, scene) && host.finish_frame(scene, images));
        let pixels = gfx::read_pixels(gfx::screen());
        if frame > 0 {
            assert(host.state.focus == 2 && tree.cursor_at(32, 32) == kgpui::CursorStyle.PointingHand);
            assert(pixels[(32 * 160 + 32) * 4] == (if frame == 1 { 34 } else { 68 }));
        }
        if frame == 1 { assert(host.state.capture == 3); }
        if frame == 2 { assert(host.actions == [3] && ui.element_action(tree, 3) == 42); }
        if frame == 3 { assert(host.actions == [99] && !host.state.keyboard); }
    }
    assert(trace == [13, 12, 14, 11]);
    print("Nested control activation, mouse capture, pressed/hover pixels, focus and key cancellation passed");
}

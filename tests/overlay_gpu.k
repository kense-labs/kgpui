import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;

fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Overlays", 160, 100, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };

    var show_overlays = true;
    let built = host.render_view(tree, ui) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex());
        let clipped = draft.child(root, kgpui::div(2).w(50).h(100).overflow_hidden().bg(kgpui::rgb(0x1e1e1e)));
        // Declared FIRST with higher priority 5 (green).
        let top_tip = draft.child(clipped,
            kgpui::div(3)
                .deferred()
                .with_priority(5)
                .anchored()
                .anchor_position(60, 30)
                .w(30)
                .h(30)
                .bg(kgpui::rgb(0x16a34a)));
        // Declared SECOND with lower priority 1 (red), extending outside clipped x=50 over blue sibling.
        let panel = draft.child(clipped,
            kgpui::div(4)
                .deferred(1)
                .anchored()
                .anchor_position(30, 20)
                .snap_to_window_with_margin(8)
                .w(80)
                .h(50)
                .bg(kgpui::rgb(0xdc2626))
                .on_click(42)
                .on_mouse_down_out(99));
        // Later sibling painted in base pass (blue).
        let sibling = draft.child(root, kgpui::div(5).w(110).h(100).bg(kgpui::rgb(0x2563eb)).on_click(7));
    };
    assert(built && host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene) && host.finish_frame(scene, images));

    let pixels = gfx::read_pixels(gfx::screen());
    // (75, 45) -> green priority-5 overlay (0x16, 0xa3, 0x4a)
    let g_off = (45 * 160 + 75) * 4;
    assert(pixels[g_off] == 0x16 && pixels[g_off + 1] == 0xa3 && pixels[g_off + 2] == 0x4a);
    // (95, 45) -> red priority-1 overlay escaping x=50 clip over blue sibling (0xdc, 0x26, 0x26)
    let r_off = (45 * 160 + 95) * 4;
    assert(pixels[r_off] == 0xdc && pixels[r_off + 1] == 0x26 && pixels[r_off + 2] == 0x26);
    // (135, 45) -> blue sibling (0x25, 0x63, 0xeb)
    let b_off = (45 * 160 + 135) * 4;
    assert(pixels[b_off] == 0x25 && pixels[b_off + 1] == 0x63 && pixels[b_off + 2] == 0xeb);

    // Clicking (95, 45) hits red overlay (id=4 -> action 42), NOT blue sibling (id=5 -> action 7).
    var actions: i64[>..<] = [];
    var batch = kgpui::begin_input(host.state, kgpui::Point { -1, -1 }, actions);
    var dismissed = false;
    let _ = batch.route_element_input(tree, host.state, kgpui::WindowInput.Pointer { 95, 45, true, true }, [], actions) { listener, ev =>
        if listener == 99 { dismissed = true; }
        kgpui::EventReply { .. }
    };
    assert(!dismissed && actions.len == 1 && ui.element_action(tree, actions[0]) == 42);

    // Clicking outside at (135, 45) triggers on_mouse_down_out(99).
    let _ = batch.route_element_input(tree, host.state, kgpui::WindowInput.Pointer { 135, 45, true, false }, [], actions) { listener, ev =>
        if listener == 99 { dismissed = true; }
        kgpui::EventReply { .. }
    };
    assert(dismissed);
    show_overlays = false;
    let rebuilt = host.render_view(tree, ui) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex());
        let clipped = draft.child(root, kgpui::div(2).w(50).h(100).overflow_hidden().bg(kgpui::rgb(0x1e1e1e)));
        let sibling = draft.child(root, kgpui::div(5).w(110).h(100).bg(kgpui::rgb(0x2563eb)).on_click(7));
    };
    assert(rebuilt && host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene) && host.finish_frame(scene, images));
    let after = gfx::read_pixels(gfx::screen());
    assert(after[r_off] == 0x25 && after[r_off + 1] == 0x63 && after[r_off + 2] == 0xeb);
    print("Deferred overlay GPU layering, clip escape, hit precedence and outside dismissal passed");
}

import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;

fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Focus order", 160, 120, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var elements = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    var snapshot = kgpui::Semantics { .. };
    let panel = kgpui::focus_handle(2);
    let mounted = host.render_view(tree, elements) { draft =>
        let root = draft.child(-1, kgpui::div(1).bg(kgpui::white()));
        let group = draft.child(root, kgpui::div(2, kgpui::Style { basis: 90, .. }).track_focus(panel).tab_stop(false).tab_group(), "", "Controls");
        for i in 3 {
            let order = if i == 0 { 2 } else if i == 1 { 1 } else { 0 };
            let button = kgpui::div(3 + i, kgpui::Style { basis: 30, .. }).on_click(100 + i).tab_index(order).tab_stop(i != 2).focus_within(kgpui::rgb(0x206040)).focus_visible(kgpui::gray(85), 2);
            let item = draft.child(group, button, "Option");
        }
        let outside = draft.child(root, kgpui::div(6, kgpui::Style { basis: 30, .. }).tab_index(1).focus_within(kgpui::rgb(0x206040)).focus_visible(kgpui::gray(85), 2), "Done");
    };
    assert(mounted && host.focus(tree, panel) && panel.is_focused(host.state));
    let expected = [4, 3, 6, 4, 5, 4, 3];
    var entered: i64[>..<] = [];
    for frame in expected.len {
        if frame == 4 {
            gfx::inject_mouse(16, 74, gfx::MOUSE_LEFT, true);
            gfx::inject_mouse(16, 74, gfx::MOUSE_LEFT, false);
        } else if frame == 6 {
            assert(host.focus_prev(tree) && host.state.focus == 6);
            assert(host.focus_prev(tree) && host.state.focus == 3);
        } else {
            assert(gfx::inject_key("Tab", true) && gfx::inject_key("Tab", false));
        }
        let opened = host.begin_event_frame(tree) { e =>
            if e.kind == kgpui::EventKind.FocusIn && e.current == e.target { entered.push(e.target); }
            kgpui::EventReply { .. }
        };
        assert(opened && host.state.focus == expected[frame] && host.dirty);
        assert(panel.contains_focused(tree, host.state) == (expected[frame] != 6));
        if frame == 4 { assert(!host.state.keyboard && host.actions.len == 1 && elements.element_action(tree, host.actions[0]) == 102); }
        else { assert(host.state.keyboard); }
        assert(elements.describe_elements(tree, host.state, snapshot) && snapshot.focus == expected[frame]);
        assert(elements.paint_elements(tree, host.state, scene) && host.finish_frame(scene, images));
        let pixels = gfx::read_pixels(gfx::screen());
        for i in 4 {
            let edge = ((15 + 30 * i) * 160 + 1) * 4;
            let focused = expected[frame] == 3 + i;
            assert(pixels[edge] == (if focused && host.state.keyboard { 85 } else if focused { 32 } else { 255 }));
            assert(tree.nodes[2 + i].bounds == (kgpui::Rect { 0, 30 * i, 160, 30 }));
            let offset = ((15 + 30 * i) * 160 + 15) * 4;
            assert(pixels[offset] == (if expected[frame] == 3 + i { 32 } else { 255 }));
        }
    }
    assert(entered == [4, 3, 6, 4, 5, 4]);
    let events = [gfx::Event { kind: gfx::EVENT_KEY, scancode: gfx::scancode("Tab") as i32, mods: gfx::MOD_SHIFT, down: true, .. }];
    let changed = desktop::route_events(tree, host.state, host.pointer, host.actions, [], events, true);
    assert(changed && host.state.focus == 4);
    print("Tab and Shift-Tab, nested focus, skipped pointer target, accessible focus and GPU colors passed");
}

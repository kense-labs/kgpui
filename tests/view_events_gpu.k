import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("View subscriptions", 160, 120, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    var app = kgpui::App<bool> { .. };
    let window = app.open_window(1);
    var controls = kgpui::Store<i64> { .. };
    var panels = kgpui::Store<bool> { .. };
    let button = controls.create(2);
    let panel = panels.create(false);
    let view = app.attach(panels, panel, window);
    var channel = kgpui::ViewEvents<i64, bool, i64> { .. };
    let token = channel.subscribe_view(app, controls, button, panels, view);
    assert(token > 0);
    var builds = 0;
    for frame in 4 {
        if app.take_frame(window) {
            builds++;
            let color = if panels.entries[panel.slot].value { 0xdddddd } else { 0x333333 };
            let built = host.render_view(tree, ui) { draft =>
                let root = draft.child(-1, kgpui::div(1).bg(kgpui::rgb(color)));
                let target = draft.child(root, kgpui::div(2).absolute().top(10).inset_left(10).square(50).on_click(42).bg(kgpui::white()));
            };
            assert(built);
        }

        if frame == 1 || frame == 2 { gfx::inject_mouse(30, 30, gfx::MOUSE_LEFT, frame == 1); }
        assert(host.begin_element_frame(tree) { id, event => kgpui::EventReply { .. } });
        for action in host.actions {
            assert(action == 2 && channel.emit_from(controls, button, ui.element_action(tree, action)));
        }
        let count = channel.deliver_views(app, controls, panels) { value, sender, event, id =>
            assert(sender.slot == button.slot && event == 42 && id == token);
            value = !value;
        };
        assert(count == (if frame == 2 { 1 } else { 0 }));
        assert(ui.paint_elements(tree, host.state, scene) && host.finish_frame(scene, images));
        let pixels = gfx::read_pixels(gfx::screen());
        assert(pixels[(80 * 160 + 90) * 4] == (if frame < 3 { 51 } else { 221 }));
    }
    assert(builds == 2);
    print("Native click, typed view event, frame coalescing and GPU readback passed");
}

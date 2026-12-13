import kgpui from "..";
import kgpui.desktop;
import gfx;
import os;
import std;

fn main() {
    let smoke = args().len > 1;
    var host = desktop::Host { .. };
    assert(host.open("kgpui / Counter", 320, 144, smoke));
    var images = desktop::Images { .. }; defer host.close(images);
    var tree = kgpui::Tree { .. };
    var elements = kgpui::Elements { .. };
    assert(host.counter_view(tree, elements, 0));
    var scene = kgpui::Scene { .. };
    var semantics = kgpui::Semantics { .. };
    var count = 0;
    var frames = 0;
    let bindings = [kgpui::Binding { 1, gfx::scancode("R"), 0, 3 }];
    while host.begin_frame(tree, bindings) {
        for action in host.actions {
            if elements.element_action(tree, action) == 72 { count++; }
            if action == 3 { count = 0; }
        }
        if host.dirty {
            if host.actions.len > 0 { assert(host.counter_view(tree, elements, count)); }
            assert(elements.paint_elements(tree, host.state, scene));
            assert(elements.describe_elements(tree, host.state, semantics));
        }
        assert(host.finish_frame(scene, images));
        if smoke {
            assert(semantics.semantic_hit(48, 44).id == 2);
            let pixels = gfx::read_pixels(gfx::screen());
            let i = 4 * (44 * 320 + 48);
            assert(pixels.len == 320 * 144 * 4 && pixels[i + 2] == (if count % 2 == 0 { 0 } else { 195 }));
            if frames == 0 {
                gfx::inject_mouse(40, 44, gfx::MOUSE_LEFT, true);
                gfx::inject_mouse(40, 44, gfx::MOUSE_LEFT, false);
            }
            if frames == 1 { assert(count == 1); gfx::inject_key("Space", true); gfx::inject_key("Space", false); }
            if frames == 2 { assert(count == 2); gfx::inject_key("R", true); gfx::inject_key("R", false); }
            if frames == 3 { assert(count == 0); break; }
            frames++;
        }
    }
    if smoke { assert(frames == 3); print(gfx::driver(), " pointer, keyboard, shortcut and RGBA readback passed"); }
}

fn counter_view(host: desktop::Host&, tree: kgpui::Tree&, elements: kgpui::Elements&, count: i64) -> bool {
    host.render_view(tree, elements) { draft =>
        let root = draft.container(-1, kgpui::div(1).column(12).padding(24, 24).bg(kgpui::white()), "Counter") { body, parent =>
            let control = kgpui::div(2).h(48).on_click(72).bg(kgpui::rgb(0))
                .when(count % 2 != 0) { e => e.bg(kgpui::rgb(0x0a5ac3)) }
            .rounded(8).foreground(kgpui::gray(255)).focus_ring(kgpui::gray(0));
            let button = body.child(parent, control, "Increment");
            let label = body.child(parent, kgpui::div(4), str("Count ", count, "    R to reset"));
        };
    }
}

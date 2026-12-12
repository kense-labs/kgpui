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
    let root = tree.add(-1, 1, kgpui::Style { inset_x: 24, inset_y: 24, gap: 12, .. });
    let button = tree.add(root, 2, kgpui::Style { basis: 48, .. });
    tree.interact(button, true, true);
    tree.nodes[button].cursor_style = kgpui::CursorStyle.PointingHand;
    var scene = kgpui::Scene { .. };
    var semantics = kgpui::Semantics { .. };
    var count = 0;
    var frames = 0;
    let bindings = [kgpui::Binding { 1, gfx::scancode("R"), 0, 3 }];
    while host.begin_frame(tree, bindings) {
        for action in host.actions {
            if action == 2 { count++; }
            if action == 3 { count = 0; }
        }
        if host.dirty {
            scene.reset();
            let viewport = host.viewport;
            scene.draw(viewport, viewport, kgpui::gray(255), kgpui::Paint.Fill { 0 });
            let node = tree.nodes[button];
            let ink = kgpui::gray(255);
            let bg = if count % 2 == 0 { kgpui::gray(0) } else { kgpui::Color { 10, 90, 195 } };
            scene.surface(node, kgpui::Face { fill: bg, border: bg, ink: ink, radius: 8, outline: host.state.keyboard && host.state.focus == 2, .. }, "Increment", kgpui::gray(0));
            scene.describe_button(node, "Increment", false);
            semantics.begin_semantics(host.state.focus);
            let window = kgpui::SemanticNode { id: 1, parent: -1, role: kgpui::Role.Window, bounds: viewport, enabled: true, .. };
            assert(semantics.add_semantic(window, "Counter") == 0 && semantics.scene_buttons(scene, 0));
            scene.label(viewport, kgpui::Rect { 24, 84, viewport.w - 48, 32 }, kgpui::gray(0), str("Count ", count, "    R to reset"));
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

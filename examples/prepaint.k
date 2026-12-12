import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
import os;

// Measure a selected segment on one frame and draw its indicator on the next.
fn main() {
    let smoke = args().len > 1;
    var host = desktop::Host { .. };
    assert(!host.request_animation_frame());
    assert(host.open("Measured tabs", 300, 96, smoke));
    var images = desktop::Images { .. };
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var elements = kgpui::Elements { .. };
    var pass = kgpui::Prepaint { .. };
    var scene = kgpui::Scene { .. };
    let built = host.render_view(tree, elements) { draft =>
        let root = draft.child(-1, kgpui::div(1).padding(12, 12).bg(kgpui::white()));
        let row = draft.child(root, kgpui::div(2, kgpui::Style { basis: 56, .. }).row(8).on_children_prepainted(91));
        let first = draft.child(row, kgpui::div(3, kgpui::Style { grow: 1, .. }).on_click(10), "Summary");
        let second = draft.child(row, kgpui::div(4, kgpui::Style { grow: 1, .. }).on_click(11), "Details");
    };
    assert(built);
    var selected = 0;
    var indicator = kgpui::Rect { .. };
    var frames = 0;
    var paints = 0;
    while host.begin_frame(tree, []) {
        for id in host.actions {
            let action = elements.element_action(tree, id);
            if action == 10 || action == 11 { selected = action - 10; }
        }
        if host.dirty {
            let previous = indicator;
            let measured = host.prepaint_view(tree, elements, pass) { listener, parent, children =>
                assert(listener == 91 && parent.id == 2 && children.len == 2);
                let box = children[selected].bounds;
                indicator = kgpui::Rect { box.x, box.y + box.h - 4, box.w, 4 };
                previous.x != indicator.x || previous.y != indicator.y || previous.w != indicator.w
            };
            assert(measured && elements.paint_elements(tree, host.state, scene));
            if smoke && frames == 0 { assert(host.request_animation_frame() && host.request_animation_frame()); }
            if previous.w > 0 { scene.draw(host.viewport, previous, kgpui::gray(23), kgpui::Paint.Fill { 0 }); }
            paints++;
        }
        assert(host.finish_frame(scene, images));
        if smoke {
            let pixels = gfx::read_pixels(gfx::screen());
            let left = pixels[4 * (66 * 300 + 40)];
            let right = pixels[4 * (66 * 300 + 240)];
            if frames == 0 { assert(host.dirty && left == 255 && right == 255); }
            if frames == 1 {
                assert(!host.dirty && left == 23 && right == 255);
                gfx::inject_mouse(230, 30, gfx::MOUSE_LEFT, true);
                gfx::inject_mouse(230, 30, gfx::MOUSE_LEFT, false);
            }
            if frames == 2 { assert(selected == 1 && host.dirty && left == 23 && right == 255); }
            if frames >= 3 { assert(!host.dirty && left == 255 && right == 23); }
            if frames == 4 { assert(paints == 4); break; }
            frames++;
        }
    }
    if smoke { assert(frames == 4); print("Measured tabs, pointer, follow-up frame, clean replay and GPU readback passed"); }
}

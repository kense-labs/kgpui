import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    surfaces();
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Scroll", 120, 90, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var elements = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    var semantics = kgpui::Semantics { .. };
    let handle = kgpui::scroll_handle(1);
    let invalid = host.render_view(tree, elements) { draft =>
        let root = draft.child(-1, kgpui::div(99).track_scroll(handle));
    };
    assert(!invalid);
    let built = host.render_view(tree, elements) { draft =>
        let root = draft.child(-1, kgpui::div(1).track_scroll(handle), "History");
        for i in 8 {
            let color = kgpui::rgba(kgpui::gray((20 + i * 20) as u8));
            let item = draft.child(root, kgpui::div(2 + i, kgpui::Style { basis: 30, .. }).bg(color).on_click(i + 100), "Item");
        }
    };
    assert(built);
    for frame in 7 {
        assert(host.begin_frame(tree, []));
        if frame == 3 || frame == 6 { assert(!host.dirty); } else { assert(host.dirty); }
        if host.dirty {
            assert(elements.paint_elements(tree, host.state, scene));
            assert(elements.describe_elements(tree, host.state, semantics));
        }
        assert(host.finish_frame(scene, images));
        let pixels = gfx::read_pixels(gfx::screen());
        let row = if frame == 0 { 0 } else if frame == 1 { 5 } else if frame == 4 { 2 } else if frame >= 5 { 3 } else { 1 };
        assert(pixels[4 * (10 * 120 + 10)] == 20 + 20 * row);
        assert(semantics.semantic_hit(10, 10).id == row + 2);
        if frame == 0 {
            assert(handle.scroll_to_bottom(tree));
            gfx::inject_mouse(10, 10, gfx::MOUSE_LEFT, true);
            gfx::inject_mouse(10, 10, gfx::MOUSE_LEFT, false);
        }
        if frame == 1 {
            assert(host.actions.len == 1 && elements.element_action(tree, host.actions[0]) == 105);
            assert(handle.scroll_to_top_of_item(tree, 1));
        }
        if frame == 2 { assert(host.state.hover == 3 && handle.scroll_to_item(tree, 2)); }
        if frame == 3 { assert(handle.scroll_to_item(tree, 4)); }
        if frame == 4 || frame == 5 { assert(handle.set_offset(tree, kgpui::Point { 0, -90 })); }
    }
    print("Queued scroll, GPU pixels, pointer activation, hover, semantics and clean replay passed");
}

fn surfaces() {
    var app = kgpui::App<bool> { .. };
    let owner = app.open_window(1);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { scroll: true, .. });
    let item = tree.add(root, 2, kgpui::Style { basis: 300, .. });
    let v = kgpui::Rect { 0, 0, 100, 80 };
    let h = kgpui::scroll_handle(1);
    assert(app.prepare_surface(owner, tree, v, true, false) && app.take_frame(owner));
    assert(h.set_offset(tree, kgpui::Point { 0, -30 }));
    assert(app.prepare_surface(owner, tree, v, false, false) && app.take_frame(owner));
    assert(app.prepare_surface(owner, tree, v, false, false) && !app.take_frame(owner));
    assert(h.scroll_to_bottom(tree));
    assert(app.prepare_surface(owner, tree, v, false, false) && app.take_frame(owner) && h.offset(tree).y == -220);
}

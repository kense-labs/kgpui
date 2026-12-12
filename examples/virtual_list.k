import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
import os;

fn render_list(host: desktop::Host&, tree: kgpui::Tree&, elements: kgpui::Elements&, list: kgpui::ListState&, h: kgpui::Heights&) -> bool {
    let size = gfx::screen_size();
    if !list.layout_list(h, kgpui::Rect { 0, 0, size.x, size.y }) { return false; }
    host.render_view(tree, elements) { draft =>
        let root = draft.child(-1, kgpui::div(1).bg(kgpui::white()), "Rows");
        let built = draft.virtual_rows(root, list, h) { body, parent, index =>
            let color = kgpui::rgba(kgpui::gray((210 + index % 40) as u8));
            let item = body.child(parent, kgpui::div(index + 2).bg(color).on_click(10 + index).focus_ring(kgpui::gray(0)), str("Row ", index));
        };
    }
}
fn main() {
    let smoke = args().len > 1;
    var host = desktop::Host { .. };
    assert(host.open("One million rows", 320, 200, smoke));
    var images = desktop::Images { .. };
    defer host.close(images);
    var scene = kgpui::Scene { .. };
    var tree = kgpui::Tree { .. };
    var elements = kgpui::Elements { .. };
    var h = kgpui::Heights { .. };
    var list = kgpui::ListState { .. };
    var semantics = kgpui::Semantics { .. };
    list.view.overscan = 2;
    assert(h.reset(1000000, 40) && render_list(host, tree, elements, list, h));
    var frame = 0;
    loop {
        let opened = host.begin_event_frame(tree) { event => list.route_list_scroll(h, 1, event) };
        if !opened { break; }
        for id in host.actions {
            let action = elements.element_action(tree, id);
            if action >= 10 { assert(list.scroll_to_item_strict(action - 10, kgpui::ScrollStrategy.Center)); }
        }
        if host.dirty || list.pending {
            assert(render_list(host, tree, elements, list, h));
            assert(elements.paint_elements(tree, host.state, scene));
            assert(elements.describe_elements(tree, host.state, semantics));
        }
        assert(host.finish_frame(scene, images));
        if smoke {
            let top = list.logical_scroll_top(h);
            let pixels = gfx::read_pixels(gfx::screen());
            assert(tree.nodes.len <= 10 && semantics.nodes.len == 6 && semantics.semantic_hit(15, 15).id == top.index + 2);
            assert(pixels[4 * (15 * 320 + 15)] == 210 + top.index % 40);
            if frame == 0 { assert(top.index == 0 && list.scroll_to_item_strict(900000, kgpui::ScrollStrategy.Center)); }
            if frame == 1 {
                assert(top.index == 899998);
                gfx::inject_mouse(15, 175, gfx::MOUSE_LEFT, true);
                gfx::inject_mouse(15, 175, gfx::MOUSE_LEFT, false);
            }
            if frame == 2 {
                assert(top.index == 900000);
                let events = [gfx::Event { kind: gfx::EVENT_MOUSE_WHEEL, y: -1.25, .. }];
                let changed = desktop::route_listeners(tree, host.state, host.pointer, host.actions, [], events, true, host.routes) { event => list.route_list_scroll(h, 1, event) };
                assert(changed);
                host.dirty = true;
            }
            if frame == 3 { assert(top.index == 900001); break; }
            frame++;
        }
    }
    if smoke { assert(frame == 3); print("One million rows, bounded mounting, click, wheel, accessibility and GPU readback passed"); }
}

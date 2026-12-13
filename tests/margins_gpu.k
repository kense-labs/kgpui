import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;

fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Physical margins", 160, 120, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    var semantics = kgpui::Semantics { .. };
    for pass in 8 {
        let column = pass % 2 == 1;
        let backwards = pass % 4 >= 2;
        let rtl = pass >= 4;
        let built = host.render_view(tree, ui) { draft =>
            var container = kgpui::div(1).role(kgpui::Role.Window).p(4).bg(kgpui::white());
            container.style.rtl = rtl;
            if column { container = if backwards { container.flex_col_reverse() } else { container.flex_col() }; }
            else { container = if backwards { container.flex_row_reverse() } else { container.flex_row() }; }
            let root = draft.child(-1, container);
            let button = draft.child(root, kgpui::div(2).size(24).m_auto().mr(6).mb(8).on_click(1).bg(kgpui::rgb(0x224466)));
            let overlay = draft.child(root, kgpui::div(3).absolute().inset_x(8).inset_y(6).m_auto().size(30).on_click(2).bg(kgpui::rgb(0x8899aa)));
        };
        assert(built && host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene));
        assert(ui.describe_elements(tree, host.state, semantics) && semantics.nodes.len == 3);
        assert(host.finish_frame(scene, images));
        let pixels = gfx::read_pixels(gfx::screen());
        for y in 120 {
            for x in 160 {
                let button = x >= 126 && x < 150 && y >= 84 && y < 108;
                let overlay = x >= 65 && x < 95 && y >= 45 && y < 75;
                let id = if overlay { 3 } else if button { 2 } else { 0 };
                let ink = if overlay { 136 } else if button { 34 } else { 255 };
                assert(pixels[(y * 160 + x) * 4] == ink);
                assert(tree.hit_target(kgpui::Point { x + 0.5, y + 0.5 }) == id);
                assert(semantics.semantic_hit(x + 0.5, y + 0.5).id == (if id == 0 { 1 } else { id }));
            }
        }
    }
    print("153600 GPU, pointer and accessibility samples matched physical auto margins");
}

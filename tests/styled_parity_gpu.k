import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;

fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("StyledParity", 160, 100, true));
    defer host.close(images);

    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };

    let built = host.render_view(tree, ui) { draft =>
        let root = draft.child(-1, kgpui::div(1).column().bg(kgpui::rgb(0x101010)));
        let card = draft.child(root, kgpui::div(2).group("card").flex().w(160).h(50));
        let badge = draft.child(card, kgpui::div(3).w(50).h(50).bg(kgpui::rgb(0x334155)).group_hover("card", kgpui::rgb(0x2563eb)));
        let ghost = draft.child(card, kgpui::div(4).invisible().w(50).h(50).bg(kgpui::rgb(0xdc2626)));
        let after = draft.child(card, kgpui::div(5).w(60).h(50).bg(kgpui::rgb(0x16a34a)));
        let plot = draft.child(root, kgpui::canvas(6, 99).w(160).h(50));
    };
    assert(built);

    // Hover the group via child "after" (id=5) -> badge (id=3) switches to group_hover blue!
    assert(host.begin_frame(tree, []));
    host.state.hover = 5;
    assert(ui.paint_elements_with(tree, host.state, scene) { c, idx, n =>
        if ui.element_canvas_tag(idx) == 99 {
            c.draw(n.mask, n.bounds, kgpui::rgb(0x9333ea).ink, kgpui::Paint.Fill { 0 });
        }
        true
    });
    assert(host.finish_frame(scene, images));

    let px = gfx::read_pixels(gfx::screen());
    // Badge at (25, 25) -> group_hover blue (0x25, 0x63, 0xeb)
    let b_off = (25 * 160 + 25) * 4;
    assert(px[b_off] == 0x25 && px[b_off + 1] == 0x63 && px[b_off + 2] == 0xeb);
    // Ghost at (75, 25) -> invisible, shows root background (0x10, 0x10, 0x10), NOT red!
    let g_off = (25 * 160 + 75) * 4;
    assert(px[g_off] == 0x10 && px[g_off + 1] == 0x10 && px[g_off + 2] == 0x10);
    // Sibling after ghost at (125, 25) -> preserved layout position, green (0x16, 0xa3, 0x4a)
    let a_off = (25 * 160 + 125) * 4;
    assert(px[a_off] == 0x16 && px[a_off + 1] == 0xa3 && px[a_off + 2] == 0x4a);
    // Canvas at (80, 75) -> custom purple (0x93, 0x33, 0xea)
    let c_off = (75 * 160 + 80) * 4;
    assert(px[c_off] == 0x93 && px[c_off + 1] == 0x33 && px[c_off + 2] == 0xea);

    print("Group hover, invisible layout preservation and canvas element GPU verification passed");
}

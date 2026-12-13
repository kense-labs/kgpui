import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;

fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("StyledText", 160, 60, true));
    defer host.close(images);

    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };

    let built = host.render_view(tree, ui) { draft =>
        let root = draft.child(-1, kgpui::div(1).bg(kgpui::rgb(0x111827)));
        // 8 ASCII chars over 160px -> 20px per char; chars [4..8) highlighted in amber (0xf59e0b).
        let lbl = draft.child(root, kgpui::div(2).w(160).h(40).text_color(kgpui::white()), "ABCD1234");
        assert(draft.styled_text(lbl, [
            kgpui::TextHighlight { 4, 8, kgpui::HighlightStyle { has_background: true, background: kgpui::rgb(0xf59e0b).ink, underline: true, tag: 9, .. } },
        ]));
    };
    assert(built && host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene) && host.finish_frame(scene, images));
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 20, 20 }) == 0);
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 120, 20 }) == 9);

    let px = gfx::read_pixels(gfx::screen());
    // Unhighlighted left half top margin (10, 4) -> root dark slate (0x11, 0x18, 0x27)
    let l_off = (4 * 160 + 10) * 4;
    assert(px[l_off] == 0x11 && px[l_off + 1] == 0x18 && px[l_off + 2] == 0x27);
    // Highlighted right half top margin (120, 4) -> amber background (0xf5, 0x9e, 0x0b)
    let r_off = (4 * 160 + 120) * 4;
    assert(px[r_off] == 0xf5 && px[r_off + 1] == 0x9e && px[r_off + 2] == 0x0b);

    print("StyledText background highlight and InteractiveText GPU verification passed");
}

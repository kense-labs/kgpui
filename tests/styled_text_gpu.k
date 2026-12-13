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
        // 8 ASCII chars at 20px font -> 12px/char: "ABCD"=[0..48), "1234"=[48..96) in amber (0xf59e0b).
        let lbl = draft.child(root, kgpui::div(2).w(160).h(40).text_size(20).text_color(kgpui::white()), "ABCD1234");
        assert(draft.styled_text(lbl, [
            kgpui::TextHighlight { 4, 8, kgpui::HighlightStyle { has_background: true, background: kgpui::rgb(0xf59e0b).ink, underline: true, tag: 9, .. } },
        ]));
    };
    assert(built && host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene) && host.finish_frame(scene, images));
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 20, 20 }) == 0);
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 72, 20 }) == 9);
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 120, 20 }) == 0);

    let px = gfx::read_pixels(gfx::screen());
    // Unhighlighted left half top margin (10, 4) -> root dark slate (0x11, 0x18, 0x27)
    let l_off = (4 * 160 + 10) * 4;
    assert(px[l_off] == 0x11 && px[l_off + 1] == 0x18 && px[l_off + 2] == 0x27);
    // Highlighted run [48..96) at (72, 4) -> amber background (0xf5, 0x9e, 0x0b)
    let r_off = (4 * 160 + 72) * 4;
    assert(px[r_off] == 0xf5 && px[r_off + 1] == 0x9e && px[r_off + 2] == 0x0b);
    // Trailing empty space [96..160) at (120, 4) stays dark slate (never stretched!).
    let t_off = (4 * 160 + 120) * 4;
    assert(px[t_off] == 0x11 && px[t_off + 1] == 0x18 && px[t_off + 2] == 0x27);

    print("StyledText background highlight and InteractiveText GPU verification passed");
}

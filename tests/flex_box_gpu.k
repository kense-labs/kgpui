import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Flex box", 180, 120, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    for pass in 2 {
        let built = host.render_view(tree, ui) { draft =>
            let root = draft.child(-1, kgpui::div(1).flex().bg(kgpui::white()).items_center().justify_center());
            var panel = kgpui::div(2).w(100).h(60).flex_none().px(6).pt(9).pb(5).border_2().border_color(kgpui::gray(0)).bg(kgpui::rgb(0xcccccc)).overflow_hidden();
            if pass == 1 { panel = panel.overflow_visible(); }
            let frame = draft.child(root, panel);
            let item = draft.child(frame, kgpui::div(3).w(150).h_full().on_click(1).bg(kgpui::rgb(0x224466)));
        };
        assert(built && host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene));
        assert(host.finish_frame(scene, images));
        let pixels = gfx::read_pixels(gfx::screen());
        let shown = pass == 1;
        for y in 120 {
            for x in 180 {
                let hit = x >= 48 && (shown || x < 138) && y >= 41 && y < 83;
                let outer = x >= 40 && x < 140 && y >= 30 && y < 90;
                let inside = x >= 42 && x < 138 && y >= 32 && y < 88;
                let expected = if outer && !inside { 0 } else if hit { 34 } else if inside { 204 } else { 255 };
                assert(pixels[(y * 180 + x) * 4] == expected);
                assert((tree.hit_target(kgpui::Point { x + 0.5, y + 0.5 }) == 3) == hit);
            }
        }
    }
    print("43,200 GPU and pointer samples matched centered borders, padding and visible/hidden overflow");
}

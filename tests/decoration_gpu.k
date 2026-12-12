import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
import dictionary;

fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Decorations", 144, 88, true));
    defer host.close(images);
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var scene = kgpui::Scene { .. };
    var prior = 0;
    for frame in 4 {
        let scale: f32 = if frame == 3 { 2 } else { 1 };
        let left = if frame == 0 { 16 } else { 24 };
        let shade: u8 = if frame < 2 { 40 } else { 64 };
        let outer = kgpui::BoxShadow { spread_radius: 6, ink: kgpui::gray(shade), .. };
        let inner = kgpui::BoxShadow { spread_radius: 5, ink: kgpui::gray(200), inset: true, .. };
        let built = host.render_view(tree, ui) { draft =>
            let root = draft.child(-1, kgpui::div(1).bg(kgpui::white()));
            let panel = draft.child(root, kgpui::div(2).absolute().top(20).inset_left(left).square(44).shadow(outer, inner).border_2().border_color(kgpui::gray(0)).bg(kgpui::rgb(0x787878)));
            let pill = draft.child(root, kgpui::div(3).absolute().top(30).inset_left(88).w(40).h(20).rounded_full().bg(kgpui::rgb(0x222222)).shadow_sm());
        };
        assert(built && host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene, scale));
        assert(host.finish_frame(scene, images));
        let texture = images.entries.get(9007199254740990);
        assert(texture && (texture.handle.id == prior) == (frame == 1));
        prior = texture.handle.id;
        let pixels = gfx::read_pixels(gfx::screen());
        for y in 88 {
            for x in 76 {
                let d = min(min(x - left, left + 43 - x), min(y - 20, 63 - y));
                let expected: u8 = if d < -6 { 255 } else if d < 0 { shade } else if d < 2 { 0 } else if d < 5 { 200 } else { 120 };
                assert(pixels[(y * 144 + x) * 4] == expected);
            }
        }
        let top = 30 * 144;
        assert(pixels[(top + 88) * 4] > 220 && pixels[(top + 108) * 4] < 45);
        assert(pixels[(40 * 144 + 108) * 4] == 34);
        assert(pixels[(51 * 144 + 108) * 4] < 255);
    }
    print("26752 decoration samples, pill corners, shadow cache and scale changes passed");
}

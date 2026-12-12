import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Opacity", 160, 120, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var elements = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    for i in 5 {
        let alpha = (i as f32) / 4;
        let built = host.render_view(tree, elements) { draft =>
            let root = draft.child(-1, kgpui::div(1).bg(kgpui::white()));
            let group = draft.child(root, kgpui::div(2, kgpui::Style { basis: 90, .. }).opacity(alpha));
            let solid = draft.child(group, kgpui::div(3, kgpui::Style { basis: 30, .. }).bg(kgpui::rgb(0)).opacity(0.5));
            let image = draft.child(group, kgpui::div(4, kgpui::Style { basis: 30, .. }).bg(kgpui::rgba(kgpui::gray(0), 0.5)));
            let gradient = draft.child(group, kgpui::div(5, kgpui::Style { basis: 30, .. }).opacity(0.5));
        };
        assert(built && host.begin_frame(tree, []));
        let painted = elements.paint_elements_with(tree, host.state, scene) { canvas, index, node =>
            if index == 4 { canvas.draw(node.mask, node.bounds, kgpui::gray(0), kgpui::Paint.Gradient { kgpui::gray(0), false }); }
            true
        };
        assert(painted && host.finish_frame(scene, images));
        let pixels = gfx::read_pixels(gfx::screen());
        for j in 3 {
            for x in [5, 150] {
                let offset = ((15 + j * 30) * 160 + x) * 4;
                let actual = pixels[offset] as i64;
                let expected = 255 - 32 * i;
                assert(actual >= expected - 2 && actual <= expected + 2);
            }
        }
    }
    print("Inherited GPU opacity on fills, textures and gradients passed");
}

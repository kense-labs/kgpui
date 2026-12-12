import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    let light, ok = kgpui::truetype(embed_file("family.ttc"), 0);
    let medium, valid = kgpui::truetype(embed_file("family.ttc"), 1);
    assert(ok && valid);
    let faces = [light, medium];
    let fonts = desktop::Fonts { faces: faces, revision: 1, .. };
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Font weights", 160, 120, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var elements = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    for pass in 2 {
        let built = host.render_view(tree, elements, fonts) { draft =>
            let root = draft.child(-1, kgpui::div(1).bg(kgpui::rgb(0)).text_size(36).text_color(kgpui::white()).line_height(60).font_weight(300));
            let one = draft.child(root, kgpui::div(2), "A");
            let two = draft.child(root, kgpui::div(3).font_weight(500).opacity(0.5), "A");
        };
        assert(built && host.begin_frame(tree, []) && elements.paint_elements(tree, host.state, scene));
        assert(tree.nodes[1].bounds.h == 60 && tree.nodes[2].bounds.y == 60);
        assert(host.finish_frame(scene, images, 0, fonts));
        assert(images.glyphs.fallbacks == 0 && images.glyphs.uploads == (if pass == 0 { 2 } else { 0 }));
        let pixels = gfx::read_pixels(gfx::screen());
        var brightest = 0;
        var dim = 0;
        for i in 9600 {
            brightest = max(brightest, pixels[i * 4]);
            dim = max(dim, pixels[(i + 9600) * 4]);
        }
        assert(brightest == 255 && dim == 128);
    }
    print("Weighted measurement, atlas separation, warm hits, line boxes and translucent text passed");
}

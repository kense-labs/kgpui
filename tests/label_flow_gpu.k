import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    let face, ok = kgpui::truetype(embed_file("shaping.ttf"));
    assert(ok);
    let faces = [face];
    let fonts = desktop::Fonts { faces: faces, revision: 1, .. };
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Alignment", 180, 120, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    for frame in 2 {
        let built = host.render_view(tree, ui, fonts) { draft =>
            let root = draft.child(-1, kgpui::div(1).bg(kgpui::rgb(0)).text_size(30).line_height(40).text_color(kgpui::white()).text_right().whitespace_normal());
            let a = draft.child(root, kgpui::div(2).text_left(), "AO");
            let b = draft.child(root, kgpui::div(3).text_center(), "AO");
            let c = draft.child(root, kgpui::div(4), "AO");
        };
        assert(built && host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene));
        assert(scene.commands.len == 4 && ui.metrics.len == 6);
        assert(ui.metrics[0].width == ui.metrics[1].width && ui.metrics[0].width * 2 == ui.records[1].element.content.width);
        if frame == 1 {
            for i in 1..4 { assert(scene.rasterize_label(i, face, i, 1)); }
        }
        assert(host.finish_frame(scene, images, 0, fonts) && images.glyphs.fallbacks == 0);
        let pixels = gfx::read_pixels(gfx::screen());
        for row in 3 {
            var ink = 0;
            for j in 7200 {
                if pixels[(row * 7200 + j) * 4] > 0 {
                    assert((j % 180) / 60 == row);
                    ink++;
                }
            }
            assert(ink > 10);
        }
    }
    print("GPU and raster alignments, ligature metrics and inherited right alignment passed");
}

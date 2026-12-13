import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;

struct Palette { bg: u32 }

fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("GlobalsAppearance", 100, 60, true));
    defer host.close(images);

    var app = kgpui::App<i64> { .. };
    let win = app.open_window(1);
    var palette = kgpui::GlobalCell<Palette> { value: Palette { 0xf8fafc }, .. };
    let tok = palette.observe_global(app, win, 1);
    assert(tok > 0);

    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };

    let off = (30 * 100 + 50) * 4;
    for step in 2 {
        let cur = palette.read_global();
        let built = host.render_view(tree, ui) { draft =>
            let root = draft.child(-1, kgpui::div(1).bg(kgpui::rgb(cur.bg)));
        };
        assert(built && host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene) && host.finish_frame(scene, images));
        let px = gfx::read_pixels(gfx::screen());
        if step == 0 {
            assert(px[off] == 0xf8 && px[off + 1] == 0xfa && px[off + 2] == 0xfc);
            assert(app.set_window_appearance(win, kgpui::WindowAppearance.Dark));
            assert(palette.update_global(app) { p =>
                p.bg = if kgpui::is_dark(app.window_appearance(win)) { 0x0f172a } else { 0xf8fafc };
                true
            });
            var notified = 0;
            let _ = palette.deliver_global(app) { o, tag, val, rev, t => notified++; };
            assert(notified == 1);
        } else {
            assert(px[off] == 0x0f && px[off + 1] == 0x17 && px[off + 2] == 0x2a);
        }
    }
    print("Window appearance and reactive global GPU pixel verification passed");
}

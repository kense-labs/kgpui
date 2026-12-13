import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;

fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("DragDrop", 160, 80, true));
    defer host.close(images);

    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    var drag = kgpui::DragSession { .. };
    var dropped_payload = 0;

    let render = fn(h: desktop::Host&, t: kgpui::Tree&, u: kgpui::Elements&, done: bool) -> bool {
        h.render_view(t, u) { draft =>
            let root = draft.child(-1, kgpui::div(1).flex());
            let card = draft.child(root, kgpui::div(2).w(80).h(80).bg(kgpui::rgb(0x1e293b)).on_drag(1, 42, 10));
            let zone = draft.child(root,
                kgpui::div(3)
                    .w(80)
                    .h(80)
                    .bg(if done { kgpui::rgb(0x16a34a) } else { kgpui::rgb(0x334155) })
                    .drag_over(kgpui::rgb(0x2563eb), 1)
                    .on_drop(1, 20));
        }
    };

    let off = (40 * 160 + 120) * 4;
    // Frame 0: idle -> drop zone is slate (0x33, 0x41, 0x55).
    assert(render(host, tree, ui, false) && host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene, 1, drag) && host.finish_frame(scene, images));
    let px0 = gfx::read_pixels(gfx::screen());
    assert(px0[off] == 0x33 && px0[off + 1] == 0x41 && px0[off + 2] == 0x55);

    // Start drag on card and hover drop zone -> drag_over paints bright blue (0x25, 0x63, 0xeb)!
    let _ = drag.step_drag(tree, kgpui::WindowInput.Pointer { 20, 40, true, false }) { tid, s => tid != s.source_id };
    let _ = drag.step_drag(tree, kgpui::WindowInput.Pointer { 120, 40, false, false }) { tid, s => tid != s.source_id };
    assert(drag.phase == kgpui::DragPhase.Active && drag.over_id == 3);
    assert(host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene, 1, drag) && host.finish_frame(scene, images));
    let px1 = gfx::read_pixels(gfx::screen());
    assert(px1[off] == 0x25 && px1[off + 1] == 0x63 && px1[off + 2] == 0xeb);

    // Release on drop zone -> Dropped payload 42 -> re-render green (0x16, 0xa3, 0x4a)!
    let ev = drag.step_drag(tree, kgpui::WindowInput.Pointer { 120, 40, false, true }) { tid, s => tid != s.source_id };
    match ev {
        Dropped d => { dropped_payload = d.payload; },
        _ => {},
    }
    assert(dropped_payload == 42 && drag.phase == kgpui::DragPhase.Idle);
    assert(render(host, tree, ui, true) && host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene, 1, drag) && host.finish_frame(scene, images));
    let px2 = gfx::read_pixels(gfx::screen());
    assert(px2[off] == 0x16 && px2[off + 1] == 0xa3 && px2[off + 2] == 0x4a);

    print("In-app drag_over highlight and drop GPU pixel verification passed");
}

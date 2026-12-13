import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn step(delta: i64) {
    return fn[delta: i64](c: kgpui::FrameContext) -> kgpui::FrameEffect {
        kgpui::FrameEffect { action: 17, value: c.focus, focus_step: delta, .. }
    };
}
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.on_next_frame(step(1)) == 0 && host.open("Frames", 120, 80, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    var ui = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    let built = host.render_view(tree, ui) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex());
        for id in [2, 3] {
            let child = draft.child(root, kgpui::div(id).w(60).tab_index(id).on_click(id).bg(kgpui::rgb(0x1e1e1e)).focus_within(kgpui::rgb(0xb1b1b1)));
        }
    };
    assert(built && host.focus(tree, kgpui::focus_handle(2)));
    assert(host.begin_frame(tree, []) && ui.paint_elements(tree, host.state, scene));
    let first = host.on_next_frame(step(1));
    assert(first > 0 && host.frame_events.len == 0 && host.finish_frame(scene, images));
    assert(host.needs_frame() && !host.dirty);
    let cancelled = host.on_next_frame(step(-1));
    assert(host.cancel_frame(cancelled) && !host.cancel_frame(cancelled));
    assert(host.begin_frame(tree, []) && host.frame_events.len == 1 && host.dirty);
    let event = host.frame_events[0];
    assert(event.context.serial == first && event.effect.value == 2 && host.state.focus == 3);
    assert(ui.paint_elements(tree, host.state, scene) && host.finish_frame(scene, images));
    let pixels = gfx::read_pixels(gfx::screen());
    assert(pixels[(30 * 120 + 20) * 4] == 30 && pixels[(30 * 120 + 80) * 4] == 177);
    assert(!host.needs_frame() && host.on_next_frame(step(0)) > 0 && host.needs_frame());
    assert(host.begin_frame(tree, []) && !host.dirty && host.frame_events.len == 1 && host.frame_events[0].effect.value == 3);
    assert(host.finish_frame(scene, images) && !host.needs_frame());
    assert(host.on_next_frame(step(-1)) > 0);
    host.set_visibility(kgpui::WindowVisibility { true, false, true });
    assert(!host.needs_frame() && host.begin_frame(tree, []) && host.frame_events.len == 0 && host.finish_frame(scene, images));
    host.set_visibility(kgpui::WindowVisibility { true, false, false });
    assert(host.needs_frame() && host.begin_frame(tree, []) && host.frame_events.len == 1);
    assert(host.frame_events[0].context.focus == 0 && host.state.focus == 3);
    assert(host.finish_frame(scene, images));
    let stale = host.on_next_frame(step(1));
    host.close(images);
    assert(!host.needs_frame() && host.open("Reopened", 120, 80, true));
    assert(host.begin_frame(tree, []) && host.frame_events.len == 0 && !host.cancel_frame(stale));
    assert(host.finish_frame(scene, images));
    print("Next-frame focus, GPU colors, clean replay, resume and teardown passed");
}

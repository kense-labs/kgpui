import kgpui from "..";
import kgpui.desktop;
import kgpui.macos;
import gfx;
import ffi;
import std;

fn optional(obj: u64, name: const u8[:]) -> u64 {
    if macos::flag1(macos::system.msg, obj, macos::selector("respondsToSelector:"), macos::selector(name)) == 0 { return 0; }
    macos::get(obj, name)
}
recursive fn find_button(obj: u64, depth: i64) -> u64 {
    if depth == 0 || obj == 0 { return 0; }
    let name = optional(obj, "accessibilityIdentifier");
    if name != 0 && ffi::cstr(macos::get(name, "UTF8String")) == "kgpui-42" { return obj; }
    let children = optional(obj, "accessibilityChildren");
    let count = macos::get(children, "count");
    for i in count {
        let found = find_button(macos::call(children, "objectAtIndex:", i), depth - 1);
        if found != 0 { return found; }
    }
    0
}
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Accessible", 200, 120, false, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    let button = tree.add(root, 42, kgpui::Style { basis: 40, .. });
    tree.interact(button, true, true);
    var bridge = macos::AccessibilityHost { .. };
    defer bridge.close();
    var s = kgpui::Semantics { .. };
    var scene = kgpui::Scene { .. };
    assert(gfx::inject_focus(true));
    assert(host.begin_frame(tree, []));
    s.begin_semantics();
    assert(s.add_semantic(kgpui::SemanticNode { id: 1, parent: -1, role: kgpui::Role.Group, bounds: host.viewport, enabled: true, .. }, "Demo") == 0);
    assert(s.add_semantic(kgpui::SemanticNode { id: 42, parent: 0, role: kgpui::Role.Button, bounds: kgpui::Rect { 10, 15, 80, 35 }, enabled: true, focusable: true, .. }, "Run") == 1);
    assert(bridge.install(s, host.viewport));
    let api = macos::system;
    let pool = macos::pool_push(api.push);
    defer macos::pool_pop(api.pop, pool);
    let window = macos::get(bridge.view, "window");
    assert(window != 0);
    let obj = find_button(window, 8);
    assert(obj != 0 && macos::get(obj, "accessibilityWindow") == window);
    let frame = macos::ax_rect(api.msg_stret, obj, macos::selector("accessibilityFrame"));
    let content = macos::ax_rect(api.msg_stret, bridge.view, macos::selector("accessibilityFrame"));
    let sx = content.w / host.viewport.w;
    let sy = content.h / host.viewport.h;
    assert(frame.w == 80 * sx && frame.h == 35 * sy && frame.x == content.x + 10 * sx && frame.y == content.y + content.h - 50 * sy);
    scene.draw(host.viewport, host.viewport, kgpui::gray(10), kgpui::Paint.Fill { 0 });
    assert(host.finish_frame(scene, images));
    assert(macos::flag0(api.msg, obj, macos::selector("accessibilityPerformPress")) != 0);
    assert(host.begin_frame(tree, []));
    assert(bridge.drain(s, host.state, host.actions) == 1 && host.actions[0] == 42 && host.state.focus == 42);
    scene.reset();
    scene.draw(host.viewport, host.viewport, kgpui::gray(host.actions[0] as u8), kgpui::Paint.Fill { 0 });
    assert(host.finish_frame(scene, images));
    let pixels = gfx::read_pixels(gfx::screen());
    assert(pixels[0] == 42);
    bridge.close();
    assert(find_button(window, 8) == 0);
    print("Native window accessibility traversal, button action and GPU readback passed");
}

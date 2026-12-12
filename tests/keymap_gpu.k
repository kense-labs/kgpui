import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Keymap", 120, 80, true));
    defer host.close(images);
    var scene = kgpui::Scene { .. };
    var app = kgpui::App<bool> { .. };
    let w = app.open_window(1);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    let child = tree.add(root, 2, kgpui::Style { basis: 40, .. });
    tree.interact(child, true, true);
    tree.layout(kgpui::Rect { 0, 0, 120, 80 });
    var router = kgpui::KeyRouter { .. };
    var map = kgpui::Keymap { .. };
    var stack = kgpui::KeyContexts { .. };
    assert(stack.push_context("Workspace") && stack.push_context("Editor mode=full"));
    let a = kgpui::Key { gfx::scancode("K"), 0 };
    let b = kgpui::Key { gfx::scancode("C"), 0 };
    assert(map.bind_keys([a], 11, "Editor"));
    assert(map.bind_keys([a, b], 22, "Workspace > Editor && mode == full"));
    host.state.focus = 2;
    var replay: kgpui::Key[>..<] = [];
    for i in 5 {
        if i != 3 {
            let code = if i == 1 { "C" } else { "K" };
            gfx::inject_key(code, true);
            gfx::inject_key(code, false);
        }

        let now = if i == 3 { 1250 } else { if i == 4 { 1300 } else { i * 100 } };
        if i == 3 { assert(app.poll_timer(now).action == 9); }
        assert(host.begin_keymap_frame(tree, app, w, router, map, stack, replay, now, 9));
        if i == 1 { assert(host.actions.len == 1 && host.actions[0] == 22); }
        else if i == 3 { assert(host.actions.len == 1 && host.actions[0] == 11); }
        else { assert(router.prefix.len == 1 && host.actions.len == 0); }
        let value = if host.actions.len > 0 { host.actions[0] } else { 0 };
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(value as u8), kgpui::Paint.Fill { 0 });
        assert(host.finish_frame(scene, images));
        assert(gfx::read_pixels(gfx::screen())[0] == value);
    }
    let blurred = desktop::keymap_events(app, w, router, map, stack, tree, host.state, host.pointer, host.actions, [], false, host.routes, replay, 1400, 9);
    assert(router.prefix.len == 0 && app.timers.len == 0 && host.state.focus == 0);
    assert(map.bind_keys([b, a], 30));
    let keys = [gfx::Event { kind: gfx::EVENT_KEY, scancode: b.code as i32, down: true, .. }];
    let changed = desktop::keymap_events(app, w, router, map, stack, tree, host.state, host.pointer, host.actions, keys, true, host.routes, replay, 1500, 9);
    assert(changed && router.prefix.len == 1);
    assert(desktop::keymap_events(app, w, router, map, stack, tree, host.state, host.pointer, host.actions, [], true, host.routes, replay, 2500, 9));
    assert(replay.len == 1 && replay[0] == b && host.actions.len == 0);
    let fallback = [kgpui::Binding { 0, gfx::scancode("R"), 0, 99 }];
    let other = [gfx::Event { kind: gfx::EVENT_KEY, scancode: gfx::scancode("R") as i32, down: true, .. }];
    assert(desktop::keymap_events(app, w, router, map, stack, tree, host.state, host.pointer, host.actions, other, true, host.routes, replay, 2800, 9, fallback));
    assert(host.actions.len == 1 && host.actions[0] == 99);
    app.shutdown();
    print("Native key sequence, scoped dispatch, timeout wake and blur passed");
}

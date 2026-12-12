import kgpui from "..";
import std;
fn main() {
    exhaust();
    var app = kgpui::App<bool> { .. };
    let w = app.open_window(1);
    let a = kgpui::Key { 1, 1 };
    let b = kgpui::Key { 2, 1 };
    let c = kgpui::Key { 3, 0 };
    let x = kgpui::Key { 4, 0 };
    var stack = kgpui::KeyContexts { .. };
    var map = kgpui::Keymap { .. };
    var router = kgpui::KeyRouter { .. };
    var out: kgpui::KeyDelivery[>..<] = [];
    assert(stack.push_context("Editor mode=full"));
    assert(map.bind_keys([a], 1, "Editor"));
    assert(map.bind_keys([b], 2));
    assert(map.bind_keys([a, b, c], 3, "mode == full"));
    assert(map.bind_keys([x, c], 4, "Editor"));
    assert(app.route_key(router, w, 1, map, stack, a, 100, 42, out) && out.len == 0);
    assert(app.pause_keys(router, 600) && app.timers.len == 0);
    assert(!app.expire_keys(router, w, 1, map, stack, 2000, out));
    assert(app.resume_keys(router, 2100, 42) && router.deadline == 2600);
    assert(app.poll_timer(2599).serial == 0 && app.poll_timer(2600).serial == router.timer);
    assert(app.expire_keys(router, w, 1, map, stack, 2600, out) && out.len == 1 && out[0].action == 1);
    out.clear();
    assert(app.route_key(router, w, 1, map, stack, a, 3000, 42, out));
    assert(app.route_key(router, w, 1, map, stack, b, 3100, 42, out) && app.timers.len == 1);
    assert(app.route_key(router, w, 1, map, stack, c, 3200, 42, out) && out.len == 1 && out[0].action == 3 && app.timers.len == 0);
    out.clear();
    assert(app.route_key(router, w, 1, map, stack, a, 3300, 42, out));
    assert(app.route_key(router, w, 1, map, stack, b, 3400, 42, out));
    assert(app.route_key(router, w, 1, map, stack, x, 3500, 42, out));
    assert(out.len == 2 && out[0].action == 1 && out[1].action == 2 && router.prefix.len == 1);
    assert(app.route_key(router, w, 1, map, stack, b, 4500, 42, out) && out.len == 4 && out[2].action == 0 && out[2].key == x && out[3].action == 2);
    out.clear();
    assert(app.route_key(router, w, 1, map, stack, a, 5000, 42, out));
    assert(!app.expire_keys(router, w, 2, map, stack, 6100, out) && out.len == 0 && app.timers.len == 0);
    assert(app.route_key(router, w, 2, map, stack, a, 6200, 42, out));
    assert(stack.push_context("Popup") && !app.expire_keys(router, w, 2, map, stack, 7200, out) && out.len == 0);
    assert(app.route_key(router, w, 2, map, stack, a, 7300, 42, out));
    assert(map.bind_keys([c], 7) && !app.expire_keys(router, w, 2, map, stack, 8300, out) && out.len == 0);
    assert(app.route_key(router, w, 2, map, stack, a, 8400, 42, out));
    assert(app.close_window(w) && app.timers.len == 0);
    let replacement = app.open_window(2);
    assert(!app.route_key(router, w, 2, map, stack, b, 8450, 42, out));
    assert(app.route_key(router, replacement, 2, map, stack, b, 8500, 42, out) && out.len == 1 && out[0].action == 2);
    app.shutdown();
    print("Chord timeout, pause, ordered replay, version changes, focus and owner reuse passed");
}

// Expand dispatched commands back to strokes and check conservation for
// every length-six input over three keys with an overlapping prefix.
fn exhaust() {
    var app = kgpui::App<bool> { .. };
    let w = app.open_window(1);
    var r = kgpui::KeyRouter { .. };
    var map = kgpui::Keymap { .. };
    var stack = kgpui::KeyContexts { .. };
    let a = kgpui::Key { 1, 0 };
    let b = kgpui::Key { 2, 0 };
    let c = kgpui::Key { 3, 0 };
    assert(map.bind_keys([a], 1) && map.bind_keys([a, b, c], 2));
    var input:     kgpui::Key[>..<]         = [];
    var output:    kgpui::Key[>..<]         = [];
    var delivered: kgpui::KeyDelivery[>..<] = [];
    for n in 729 {
        input.clear();
        output.clear();
        delivered.clear();
        var code = n;
        for i in 6 {
            let key = kgpui::Key { 1 + code % 3, 0 };
            code /= 3;
            input.push(key);
            assert(app.route_key(r, w, 1, map, stack, key, 10000 * n + i, 100, delivered));
            assert(app.timers.len <= 1);
        }
        let expired = app.expire_keys(r, w, 1, map, stack, 10000 * n + 2000, delivered);
        assert(app.timers.len == 0 && r.prefix.len == 0);
        for event in delivered {
            if event.action == 2 { output.append([a, b, c]); }
            else if event.action == 1 { output.push(a); }
            else { output.push(event.key); }
        }
        assert(output == input);
    }
    app.shutdown();
}

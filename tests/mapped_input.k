import kgpui from "..";
import std;

// A can stand alone or start AB. B and C have ordinary fallback bindings.
// Compare every length-five trace against a one-bit reference machine.
fn main() {
    var app = kgpui::App<bool> { .. };
    let w = app.open_window(1);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    tree.interact(root, true, true);
    tree.layout(kgpui::Rect { 0, 0, 100, 100 });
    var router = kgpui::KeyRouter { .. };
    var map = kgpui::Keymap { .. };
    var contexts = kgpui::KeyContexts { .. };
    let a = kgpui::Key { 1, 0 };
    let b = kgpui::Key { 2, 0 };
    assert(map.bind_keys([a], 11) && map.bind_keys([a, b], 12));
    let bindings = [kgpui::Binding { 1, 1, 0, 21 }, kgpui::Binding { 1, 2, 0, 22 }, kgpui::Binding { 1, 3, 0, 23 }];
    var actions:   i64[>..<]                = [];
    var replay:    kgpui::Key[>..<]         = [];
    var expected:  i64[>..<]                = [];
    var delivered: kgpui::KeyDelivery[>..<] = [];
    for n in 16807 {
        var code = n;
        var pending = false;
        var state = kgpui::State { focus: 1, .. };
        var now = 10000 * n;
        for i in 5 {
            let symbol = code % 7;
            code /= 7;
            now += 100;
            state.focus = 1;
            var batch = kgpui::begin_input(state, kgpui::Point { -1, -1 }, actions);
            expected.clear();
            if symbol == 6 {
                delivered.clear();
                now += 1000;
                let expired = app.expire_keys(router, w, 1, map, contexts, now, delivered);
                kgpui::flush_keys(delivered, replay, actions);
                assert(expired == pending);
                if pending { expected.push(11); }
                pending = false;
            } else {
                let key = 1 + symbol % 3;
                let cancel = symbol == 3 || symbol == 4;
                var input = kgpui::WindowInput.Blur;
                if symbol != 5 { input = kgpui::WindowInput.Key { key, 0, true, false, false, false, false }; }
                let handled = batch.route_mapped(tree, state, input, bindings, actions, app, w, router, map, contexts, replay, now, 99) { e =>
                    let listener = e.kind == kgpui::EventKind.KeyDown && e.phase == kgpui::Phase.Bubble;
                    kgpui::EventReply { prevent: listener && cancel, action: if listener { 30 + key } else { 0 }, .. }
                };
                if symbol != 5 { expected.push(30 + key); }
                if cancel || symbol == 5 { pending = false; }
                else if pending && key == 2 { expected.push(12); pending = false; }
                else {
                    if pending { expected.push(11); }
                    pending = key == 1;
                    if !pending { expected.push(20 + key); }
                }
            }
            assert(expected == actions && replay.len == 0);
            assert(router.prefix.len == (if pending { 1 } else { 0 }) && app.timers.len == router.prefix.len);
        }
        app.reset_keys(router);
    }
    var state = kgpui::State { focus: 1, .. };
    for i in 2 {
        var batch = kgpui::begin_input(state, kgpui::Point { -1, -1 }, actions);
        let key = kgpui::WindowInput.Key { 1, 0, true, false, false, false, false };
        let handled = batch.route_mapped(tree, state, key, bindings, actions, app, w, router, map, contexts, replay, i * 1000, 99) { e =>
            kgpui::EventReply { stop: true, prevent: i == 1, action: 31, .. }
        };
        assert(handled);
        if i == 0 { assert(actions == [31]); }
        else { assert(actions == [11, 31] && app.timers.len == 0 && router.prefix.len == 0); }
    }
    app.shutdown();
    print("16807 mapped key, prevention, fallback, blur and timeout traces passed");
}

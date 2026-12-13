import kgpui from "..";
import std;
fn main() {
    call_sites();
    mixed();
    var table = kgpui::KeyedState<i64> { .. };
    var store = kgpui::Store<i64> { .. };
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var count = 0;
    var held = kgpui::Entity<i64> { .. };
    var rejected = kgpui::Entity<i64> { .. };
    var old_id = 0;
    for frame in 7 {
        let ok = table.state_frame(store, 12) { items, values =>
            ui.render_elements(tree, state, kgpui::Rect { 0, 0, 120, 80 }) { draft =>
                let root = draft.child(-1, kgpui::div(1));
                if frame == 2 {
                    rejected = draft.use_keyed_state(items, values, root, "draft") { id => 9 };
                    let bad = draft.child(root, kgpui::div(1));
                } else {
                    if frame == 1 || frame >= 4 {
                        let child = draft.child(root, draft.keyed(root, "count"));
                    }
                    if frame != 4 {
                        let item = draft.use_keyed_state(items, values, root, "count") { id => count++; 5 };
                        let same = draft.use_keyed_state(items, values, root, kgpui::name_id("count")) { id => count++; 6 };
                        assert(item.slot == same.slot && item.generation == same.generation);
                        if frame == 0 { held = item; }
                        if frame < 4 { assert(item.slot == held.slot && item.generation == held.generation); }
                        if frame == 3 { let child = draft.child(root, draft.keyed(root, "count")); }
                    }
                }
            }
        };
        assert(ok == (frame != 2) && count == (if frame < 5 { 1 } else { 2 }));
        assert(ui.paths.len == 1 && ui.records.len == (if frame == 0 { 1 } else { 2 }));
        if frame == 0 { old_id = ui.paths[0].id; assert(ui.lookup_id(0, "count") == 0); }
        else { assert(ui.lookup_id(0, "count") == old_id); }
        assert(store.alive(held) == (frame < 4));
        if frame >= 2 { assert(rejected.generation > 0 && !store.alive(rejected)); }
    }
    assert(table.release_state(store));
    var last = [kgpui::Entity<i64> { .. }; 16];
    var initialized = 0;
    for frame in 512 {
        let ok = table.state_frame(store, 12) { items, values =>
            ui.render_elements(tree, state, kgpui::Rect { 0, 0, 120, 80 }) { draft =>
                let root = draft.child(-1, kgpui::div(1));
                for j in 16 {
                    let i = if frame % 2 == 0 { j } else { 15 - j };
                    let index = frame + i;
                    let token = draft.use_keyed_state(items, values, root, [kgpui::name_id("row"), kgpui::integer_id(index as u64)]) { id => initialized++; index };
                    let value = values.read(token);
                    assert(value && value == index);
                    if i == 15 { last[frame % 16] = token; }
                }
            }
        };
        assert(ok && ui.records.len == 1 && ui.paths.len == 16 && table.keys.len == 16 && store.entries.len <= 17);
        assert(initialized == 16 + frame);
    }
    assert(table.release_state(store));
    for token in last { assert(!store.alive(token)); }
    print("State-only paths, shared element keys, frame rejection and 512 reordered windows passed");
}
fn mixed() {
    var a = kgpui::KeyedState<i64> { .. };
    var b = kgpui::KeyedState<bool> { .. };
    var numbers = kgpui::Store<i64> { .. };
    var flags = kgpui::Store<bool> { .. };
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var builds = 0;
    for frame in 4 {
        let built = a.state_frame(numbers, 2) { counters, ints =>
            b.state_frame(flags, 2) { switches, bools =>
                ui.render_elements(tree, state, kgpui::Rect { 0, 0, 120, 80 }) { draft =>
                    let where = kgpui::location_id("demo.k", 40, 5);
                    let n = draft.use_keyed_state(counters, ints, -1, where) { id => builds++; 7 };
                    let f = draft.use_keyed_state(switches, bools, -1, where) { id => builds++; true };
                    assert(ints.alive(n) && bools.alive(f));
                    let root = draft.child(-1, kgpui::div(8));
                    if frame == 1 {
                        let bad = draft.use_keyed_state(counters, ints, 99, "bad") { id => builds++; 10 };
                        assert(bad.generation == 0);
                    }
                }
            }
        };
        assert(built == (frame != 1) && builds == 2 && ui.paths.len == 1);
    }
}

fn call_sites() {
    var table = kgpui::KeyedState<i64> { .. };
    var store = kgpui::Store<i64> { .. };
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var builds = 0;
    for step in 4 {
        let built = table.state_frame(store, 23) { items, values =>
            ui.render_elements(tree, state, kgpui::Rect { 0, 0, 120, 80 }) { draft =>
                let root = draft.child(-1, kgpui::div(1));
                for i in 2 {
                    let parent = draft.child(root, draft.keyed(root, "panel", i));
                    let line = src_line();
                    let a = draft.use_state(items, values, parent) { id => builds++; 10 + i };
                    let b = draft.use_state(items, values, parent) { id => builds++; 20 + i };
                    let same = draft.use_keyed_state(items, values, parent, kgpui::location_id(src_file(), line + 1, 0)) { id => builds++; -1 };
                    assert(a.slot == same.slot && a.generation == same.generation && a.slot != b.slot);
                    let first = values.read(a);
                    let second = values.read(b);
                    assert(first && second && first == 10 + i && second == 20 + i);
                }
            }
        };
        assert(built && builds == 4 && table.keys.len == 4);
    }
    print("Caller locations and parent scopes retained four independent states");
}

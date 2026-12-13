import kgpui from "..";
import std;
fn main() {
    parts();
    reorder();
    rollback();
    collisions();
    churn();
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    for i in 2 {
        let built = ui.render_elements(tree, state, kgpui::Rect { 0, 0, 100, 100 }) { draft =>
            let panel = draft.keyed(-1, "panel");
            let root = draft.child(-1, panel);
            let e = draft.keyed(root, "save").on_click(42);
            let button = draft.child(root, e);
        };
        assert(built && ui.lookup_id(0, "save") == 4503599627370497);
    }
}

fn parts() {
    var ui = kgpui::Elements { .. };
    var store = kgpui::Store<i64> { .. };
    let first = store.create(4);
    assert(store.destroy(first));
    let replacement = store.create(5);
    let root = ui.child(-1, kgpui::div(1));
    let bytes = "abcdefghijklmnop";
    let keys = [
        kgpui::name_id("0"), kgpui::integer_id(0), kgpui::integer_id(18446744073709551615),
        kgpui::name_id(""), kgpui::indexed_id("", 0), kgpui::name_id("row-0"), kgpui::indexed_id("row", 0),
        kgpui::indexed_id("row", -1), kgpui::indexed_id("row", 1), kgpui::path_id(bytes),
        kgpui::name_id(bytes), kgpui::uuid_id(bytes), kgpui::opaque_id("abcdefghijklmnopqrst"),
        kgpui::location_id("main.k", 1, 2), kgpui::location_id("main.k", 2, 1),
        kgpui::focus_id(kgpui::focus_handle(1)), kgpui::integer_id(1),
        kgpui::entity_id("data", first), kgpui::entity_id("data", replacement), kgpui::entity_id("other", replacement),
    ];
    for i in keys.len {
        let node = ui.keyed(root, keys[i]);
        assert(ui.child(root, node) == i + 1 && ui.lookup_id(root, keys[i]) == kgpui::first_path_id + i);
    }
    var name: u8[>..] = [];
    name.append("中文😀");
    let owned = ui.keyed(root, name);
    name.clear();
    name.append("other");
    assert(ui.child(root, owned) > 0 && ui.lookup_id(root, "中文😀") == owned.id);
    assert(ui.lookup_id(root, name) == 0);
    let left = [kgpui::name_id("a"), kgpui::name_id("bc")];
    let right = [kgpui::name_id("ab"), kgpui::name_id("c")];
    let a = ui.keyed_path(root, left);
    let b = ui.keyed_path(root, right);
    assert(a.id != b.id && ui.child(root, b) > 0 && ui.child(root, a) > 0);
    assert(ui.lookup_path(root, left) == a.id && ui.lookup_path(root, right) == b.id);
    let z = ui.keyed(root, [97, 0, 98]);
    assert(ui.child(root, z) > 0 && ui.lookup_id(root, "a") == 0 && ui.lookup_id(root, [97, 0, 98]) == z.id);
    let malformed: u8[1] = [255];
    let invalid = [kgpui::name_id(malformed), kgpui::uuid_id("bad"), kgpui::opaque_id(""), kgpui::location_id("bad", -1, 1), kgpui::focus_id(kgpui::focus_handle(0)), kgpui::entity_id("store", kgpui::Entity<i64> { .. })];
    for key in invalid {
        var bad = kgpui::Elements { .. };
        let e = bad.keyed(-1, key);
        assert(e.id == 0 && bad.failed && bad.issued == 0);
    }
}

fn reorder() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var semantic = kgpui::Semantics { .. };
    var active = 0;
    var other = 0;
    var scroller = 0;
    let view = kgpui::Rect { 0, 0, 200, 80 };
    for pass in 5 {
        let order = if pass % 2 == 0 { [1, 2] } else { [2, 1] };
        let ok = ui.render_elements(tree, state, view) { draft =>
            let root = draft.child(-1, draft.keyed(-1, "window").flex_row());
            let added = draft.children(root, order) { body, parent, index, key =>
                let visible = body.when(parent, pass != 3 || key != 1) { panel, p =>
                    let owner = panel.child(p, panel.keyed(p, "column", key).w(100).flex_none().track_scroll());
                    let action = panel.keyed(owner, "save").h(40).on_click(10 + key);
                    let leaf = panel.child(owner, action, "", "Save");
                    let body_index = panel.child(owner, panel.keyed_path(owner, [kgpui::name_id("list"), kgpui::integer_id(3)]).h(120));
                };
                assert(visible);
            };
            assert(added);
        };
        assert(ok);
        if pass == 0 {
            active = ui.lookup_id(1, "save");
            other = ui.lookup_id(4, "save");
            scroller = ui.lookup_id(0, "column", 1);
            assert(active > 0 && other > 0 && active != other);
            let press = kgpui::dispatch(state, tree.targets, kgpui::Input { x: 10, y: 10, down: true, .. });
            assert(state.capture == active && state.focus == active);
            assert(kgpui::scroll_handle(scroller).set_offset(tree, kgpui::Point { 0, -12 }));
        }
        if pass < 3 {
            let column = if pass % 2 == 0 { 1 } else { 4 };
            assert(ui.lookup_id(column, "save") == active && ui.lookup_id(5 - column, "save") == other);
            assert(tree.nodes[column].id == scroller && tree.nodes[column].offset == 12);
            assert(tree.nodes[5 - column].offset == 0 && state.capture == active && state.focus == active);
            assert(ui.describe_elements(tree, state, semantic) && semantic.focus == active);
            assert(ui.element_action(tree, active) == 11 && ui.element_action(tree, other) == 12);
            assert(ui.paths.len == 7);
        } else {
            assert(state.focus == 0 && state.capture == 0 && ui.element_action(tree, active) == 0);
            assert(!kgpui::focus_handle(active).focus(tree, state));
            if pass == 3 {
                assert(ui.lookup_id(0, "column", 1) == 0 && ui.lookup_id(1, "save") == other && ui.paths.len == 4);
            } else {
                assert(ui.lookup_id(1, "save") != active && ui.lookup_id(4, "save") == other);
                assert(ui.lookup_id(0, "column", 1) != scroller && tree.nodes[1].offset == 0);
                assert(ui.paths.len == 7);
            }
        }
    }
    print("Scoped duplicate names, focus, capture, scroll and recreation passed");
}

fn rollback() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let view = kgpui::Rect { 0, 0, 100, 100 };
    let base = kgpui::first_path_id;
    let old = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, kgpui::div(base));
        let child = draft.child(root, draft.keyed(root, "kept").h(50).on_click(42));
    };
    assert(old && ui.lookup_id(0, "kept") == base + 1);
    let press = kgpui::dispatch(state, tree.targets, kgpui::Input { x: 10, y: 10, down: true, .. });
    let kept = state.capture;
    assert(kept == base + 1);
    var last = 0;
    for fault in 6 {
        let bad = ui.render_elements(tree, state, view) { draft =>
            let root = draft.child(-1, kgpui::div(base));
            let pending = draft.keyed(root, "tentative");
            assert(pending.id > last);
            last = pending.id;
            let child = draft.child(root, pending);
            if fault == 0 { let duplicate = draft.child(root, draft.keyed(root, "tentative")); }
            if fault == 1 { let stolen = draft.child(root, kgpui::div(kept)); }
            if fault == 2 { let moved = draft.child(child, draft.keyed(root, "wrong")); }
            if fault == 3 { let order = draft.child(root, draft.keyed(9999, "bad")); }
            if fault == 4 { let no_parts: kgpui::ElementId[0] = []; let empty = draft.child(root, draft.keyed_path(root, no_parts)); }
            if fault == 5 { let invalid = draft.child(root, draft.keyed(root, "late").h(-1)); }
        };
        assert(!bad && ui.paths.len == 1 && ui.lookup_id(0, "kept") == kept && ui.lookup_id(0, "tentative") == 0);
        assert(state.capture == kept && state.focus == kept && ui.element_action(tree, kept) == 42);
    }
    let next = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, kgpui::div(base));
        let child = draft.child(root, draft.keyed(root, "tentative"));
    };
    assert(next && ui.lookup_id(0, "tentative") > last && ui.lookup_id(0, "kept") == 0);
    var limit = kgpui::Elements { issued: base - 1, .. };
    let top = limit.keyed(-1, "last");
    assert(top.id == 9007199254740991 && limit.child(-1, top) == 0);
    let extra = limit.keyed(0, "extra");
    assert(extra.id == 0 && limit.failed);
    print("Failed drafts, numeric reservations and exhaustion passed");
}

fn collisions() {
    // Bypass digest computation to force all paths into one bucket.
    var table = kgpui::Elements { .. };
    for i in 64 {
        let bytes = str(i % 8);
        let slot = table.index_path(i / 8, i + 1, 7, bytes, i);
        assert(slot == i);
    }
    for i in 64 {
        let bytes = str(i % 8);
        assert(kgpui::find_path(table.paths, table.key_bytes, 63, i / 8, bytes) == i);
    }
    assert(kgpui::find_path(table.paths, table.key_bytes, 63, 0, "missing") == -1);
    assert(kgpui::find_path(table.paths, table.key_bytes, 63, 9, "1") == -1);
}

fn churn() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let view = kgpui::Rect { 0, 0, 100, 80 };
    var prior = [0; 32];
    var peak = 0;
    for step in 512 {
        let built = ui.render_elements(tree, state, view) { draft =>
            let root = draft.child(-1, kgpui::div(1).track_scroll());
            for i in 32 {
                let key = step + (if step % 2 == 0 { i } else { 31 - i });
                let button = draft.keyed(root, "item", key).h(24).on_click(key + 1);
                let index = draft.child(root, button);
            }
        };
        assert(built && ui.paths.len == 32 && ui.buckets.count <= 32);
        if step == 0 { peak = ui.key_bytes.len; }
        assert(ui.key_bytes.len == peak);
        for i in 32 {
            let id = ui.lookup_id(0, "item", step + i);
            assert(id != 0 && ui.element_action(tree, id) == step + i + 1);
            if step > 0 && i < 31 { assert(id == prior[i + 1]); }
            prior[i] = id;
        }
        assert(ui.lookup_id(0, "item", step - 1) == 0 && ui.issued == 32 + step);
    }
    print("512 rolling windows retained exactly 32 live paths");
}

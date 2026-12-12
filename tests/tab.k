import kgpui from "..";
import std;
fn main() {
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let root = tree.add(-1, 1, kgpui::Style { scroll: true, .. });
    let a = tree.add(root, 2, kgpui::Style { basis: 80, .. });
    let b = tree.add(root, 3, kgpui::Style { basis: 80, .. });
    let before = tree.add(root, 4, kgpui::Style { basis: 18, .. });
    let after = tree.add(root, 5, kgpui::Style { basis: 18, .. });
    let zero = tree.add(root, 6, kgpui::Style { basis: 18, .. });
    let other = tree.add(root, 7, kgpui::Style { basis: 18, .. });
    let x = tree.add(a, 8, kgpui::Style { basis: 18, .. });
    let y = tree.add(a, 9, kgpui::Style { basis: 18, .. });
    let subgroup = tree.add(a, 10, kgpui::Style { basis: 18, .. });
    let z = tree.add(subgroup, 11, kgpui::Style { basis: 18, .. });
    let w = tree.add(b, 12, kgpui::Style { basis: 18, .. });
    let disabled = tree.add(b, 13, kgpui::Style { basis: 18, .. });
    let hidden = tree.add(b, 14, kgpui::Style { basis: 18, .. });
    for i in [a, before, after, zero, other, x, y, z, w, hidden] { tree.interact(i, true, true); }
    tree.interact(disabled, false, false);
    tree.nodes[hidden].hidden = true;
    tree.nodes[before].tab.index = -1;
    tree.nodes[after].tab.index = 1;
    tree.nodes[a].tab = kgpui::TabPolicy { 0, true, false };
    tree.nodes[b].tab.group = true;
    tree.nodes[x].tab.index = 3;
    tree.nodes[y].tab.index = 0;
    tree.nodes[subgroup].tab = kgpui::TabPolicy { 0, true, true };
    tree.nodes[z].tab.index = -100;
    tree.nodes[w].tab.index = 1;
    let rect = kgpui::Rect { 10, 20, 180, 64 };
    tree.layout(rect);
    let expected = [4, 6, 7, 9, 11, 12, 8, 5];
    assert(tree.targets[0].id == 2 && tree.targets[1].id == 8 && tree.targets[2].id == 9);
    for i in expected.len * 2 {
        assert(tree.focus_next(state) && state.focus == expected[i % expected.len] && state.keyboard);
    }
    state.focus = 0;
    for i in expected.len * 2 {
        assert(tree.focus_prev(state) && state.focus == expected[expected.len - 1 - i % expected.len]);
    }
    let group = kgpui::focus_handle(2);
    assert(group.focus(tree, state, false) && !state.keyboard && group.is_focused(state));
    assert(tree.focus_next(state) && state.focus == 9 && group.contains_focused(tree, state));
    assert(!kgpui::focus_handle(3).contains_focused(tree, state));
    assert(!kgpui::focus_handle(13).focus(tree, state) && !kgpui::focus_handle(14).focus(tree, state) && state.focus == 9);
    let next = kgpui::dispatch(state, tree.targets, kgpui::Input { tab: true, .. });
    assert(next == 0 && state.focus == 11);
    assert(kgpui::focus_handle(5).focus(tree, state) && tree.nodes[0].offset > 0);
    assert(group.focus(tree, state) && tree.nodes[0].offset == 0);
    state.focus = 999;
    assert(tree.focus_prev(state) && state.focus == 5);
    for i in tree.nodes.len { tree.nodes[i].tab.stop = false; }
    tree.layout(rect);
    assert(!tree.focus_next(state) && !tree.focus_prev(state) && state.focus == 5);
    let stay = kgpui::dispatch(state, tree.targets, kgpui::Input { tab: true, .. });
    assert(stay == 0 && state.focus == 5);
    modal();
    deep();
    matrix();
    loading();
    print("Tab grouping, stable ties, non-stops, scope isolation, reverse and deep traversal passed");
}
fn modal() {
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { focus: 2, .. };
    let root = tree.add(-1, 1, kgpui::Style { flow: kgpui::Flow.Stack, .. });
    let opener = tree.add(root, 2, kgpui::Style { .. });
    let panel = tree.add(root, 3, kgpui::Style { scroll: true, .. });
    tree.interact(opener, true, true);
    tree.nodes[panel].hidden = true;
    for i in 3 {
        let child = tree.add(panel, 4 + i, kgpui::Style { basis: 30, .. });
        tree.interact(child, true, true);
        tree.nodes[child].tab.index = 2 - i;
        tree.nodes[child].tab.stop = i != 2;
    }
    tree.layout(kgpui::Rect { 0, 0, 200, 60 });
    assert(tree.open_scope(state, panel) && state.focus == 5);
    assert(!kgpui::focus_handle(2).focus(tree, state));
    assert(tree.focus_prev(state) && state.focus == 4);
    assert(kgpui::focus_handle(6).focus(tree, state) && tree.nodes[panel].offset > 0);
    assert(tree.focus_next(state) && state.focus == 5);
    assert(tree.close_scope(state) && state.focus == 2);
}
fn deep() {
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    for i in 10000 {
        let n = tree.add(i - 1, i + 1, kgpui::Style { basis: 50, .. });
        tree.interact(n, true, true);
        tree.nodes[n].tab.group = true;
    }
    tree.layout(kgpui::Rect { 0, 0, 100, 50 });
    assert(tree.focus_prev(state) && state.focus == 10000);
    assert(tree.focus_next(state) && state.focus == 1);
}

// A linear reference walks explicit paint IDs sorted by their full paths.
// Compare it with both the cached permutation and the standalone input API.
fn matrix() {
    let expected = [3, 5, 6, 2, 4];
    let indices = [1, -1, 2, 0, 0];
    let rect = kgpui::Rect { 0, 0, 90, 100 };
    var cases = 0;
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    for stops in 32 {
        for focusable in 32 {
            let rebuilt = tree.rebuild(state, rect) { draft =>
                let root = draft.add(-1, 1, kgpui::Style { .. });
                for k in 5 {
                    let n = draft.add(root, 2 + k, kgpui::Style { basis: 20, .. });
                    draft.interact(n, (focusable & (1 << k)) != 0, k % 2 == 0);
                    draft.nodes[n].tab = kgpui::TabPolicy { indices[k], false, (stops & (1 << k)) != 0 };
                }
                true
            };
            assert(rebuilt);
            for start in 6 {
                for reverse in [false, true] {
                    let valid = start < 5 && (focusable & (1 << (expected[start] - 2))) != 0;
                    let initial = if valid { expected[start] } else { 0 };
                    var reference = initial;
                    var at = if valid { start } else if reverse { 0 } else { 4 };
                    for step in 5 {
                        at = (at + (if reverse { 4 } else { 1 })) % 5;
                        let id = expected[at];
                        if (focusable & stops & (1 << (id - 2))) != 0 { reference = id; break; }
                    }
                    state = kgpui::State { focus: initial, .. };
                    let moved = tree.move_focus(state, reverse);
                    assert(state.focus == reference && moved == ((focusable & stops) != 0));
                    for cached in [false, true] {
                        state = kgpui::State { focus: initial, .. };
                        let input = kgpui::Input { tab: true, reverse: reverse, .. };
                        let action = if cached { kgpui::dispatch(state, tree.targets, input, tree.tab_order) } else { kgpui::dispatch(state, tree.targets, input) };
                        assert(action == 0 && state.focus == reference && state.keyboard);
                    }
                    cases++;
                }
            }
        }
    }
    assert(cases == 12288);
    print(cases, " forward and reverse focus cases passed");
}

fn loading() {
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    let active = tree.add(root, 2, kgpui::Style { basis: 20, .. });
    let busy = tree.add(root, 3, kgpui::Style { basis: 20, .. });
    tree.interact(active, true, true);
    tree.interact(busy, true, false);
    tree.nodes[busy].tab.index = -1;
    tree.layout(kgpui::Rect { 0, 0, 40, 40 });
    assert(tree.focus_next(state) && state.focus == 3);
    let activate = kgpui::dispatch(state, tree.targets, kgpui::Input { activate: true, .. });
    assert(activate == 0 && state.focus == 3);
    assert(tree.focus_next(state) && state.focus == 2);
    let press = kgpui::dispatch(state, tree.targets, kgpui::Input { x: 5, y: 25, down: true, .. });
    assert(press == 0 && state.focus == 3 && state.capture == 0);
}

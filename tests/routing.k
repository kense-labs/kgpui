import kgpui from "..";
fn main() {
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 100, kgpui::Style { .. });
    for id in [1, 2] {
        let node = tree.add(root, id, kgpui::Style { basis: 40, .. });
        tree.interact(node, true, true);
    }
    tree.layout(kgpui::Rect { 0, 0, 100, 100 });
    let keys = [kgpui::Binding { 1, 9, 0, 101 }, kgpui::Binding { 2, 9, 0, 102 }];
    var actions: i64[>..<] = [42];
    var state = kgpui::State { .. };
    let chord = kgpui::WindowInput.Key { 9, 0, true, false, false, false, false };
    var batch = kgpui::begin_input(state, kgpui::Point { 0, 0 }, actions);
    batch.route(tree, state, kgpui::WindowInput.Pointer { 10, 10, true, true }, keys, actions);
    batch.route(tree, state, chord, keys, actions);
    batch.route(tree, state, kgpui::WindowInput.Key { 10, 0, true, false, true, false, false }, keys, actions);
    batch.route(tree, state, chord, keys, actions);
    batch.route(tree, state, kgpui::WindowInput.Key { 11, 0, true, true, false, false, true }, keys, actions);
    assert(batch.end_input(tree, state, actions) && actions.len == 3);
    assert(actions[0] == 1 && actions[1] == 101 && actions[2] == 102 && state.focus == 2);
    batch = kgpui::begin_input(state, batch.cursor, actions);
    batch.route(tree, state, kgpui::WindowInput.Pointer { 10, 10, true, false }, keys, actions);
    assert(state.capture == 1);
    batch.route(tree, state, kgpui::WindowInput.Blur, keys, actions);
    batch.route(tree, state, kgpui::WindowInput.Pointer { 10, 10, false, true }, keys, actions);
    tree.targets[0].bounds = kgpui::Rect { -10, -10, 15, 15 };
    assert(batch.end_input(tree, state, actions) && actions.len == 0);
    assert(state.capture == 0 && state.focus == 0 && state.hover == 0);
}

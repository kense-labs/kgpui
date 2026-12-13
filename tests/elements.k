import kgpui from "..";
import std;
fn main() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var scene = kgpui::Scene { .. };
    var state = kgpui::State { .. };
    var a11y = kgpui::Semantics { .. };
    let viewport = kgpui::Rect { 0, 0, 180, 100 };
    let built = ui.render_elements(tree, state, viewport) { draft =>
        let root = draft.container(-1, kgpui::div(1).padding(10, 10).bg(kgpui::white()).foreground(kgpui::gray(17), 14), "Window") { body, parent =>
            let row = body.child(parent, kgpui::div(2, kgpui::Style { basis: 40, .. }).row(10));
            let button = body.child(row, kgpui::div(3, kgpui::Style { basis: 60, .. }).on_click(72).bg(kgpui::blue()).hover(kgpui::rgb(0x440000)).pressed(kgpui::rgb(0x880000)), "Edit", "Edit item");
            let next = body.child(row, kgpui::div(4, kgpui::Style { basis: 70, .. }).on_click(73), "Copy");
        };
    };
    assert(built && tree.targets.len == 2 && tree.nodes[2].bounds.x == 10 && tree.nodes[3].bounds.x == 80);
    assert(ui.paint_elements(tree, state, scene));
    assert(scene.commands.len == 4 && scene.commands[2].ink.r == 17 && scene.bytes == "EditCopy");
    let down = kgpui::dispatch(state, tree.targets, kgpui::Input { x: 15, y: 15, down: true, .. });
    assert(state.focus == 3 && state.capture == 3 && ui.paint_elements(tree, state, scene) && scene.commands[1].ink.r == 136);
    assert(ui.describe_elements(tree, state, a11y) && a11y.nodes.len == 3 && a11y.focus == 3);
    assert(a11y.nodes[1].parent == 0 && a11y.semantic_hit(15, 15).id == 3);
    let id = kgpui::dispatch(state, tree.targets, kgpui::Input { x: 15, y: 15, up: true, .. });
    assert(ui.element_action(tree, id) == 72 && ui.paint_elements(tree, state, scene) && scene.commands[1].ink.r == 68);
    let generation = a11y.generation;
    for pass in 4 {
        let ok = ui.render_elements(tree, state, viewport) { draft =>
            var window = kgpui::div(1, kgpui::Style { scroll: true, clip: true, .. }).foreground(kgpui::gray(1), 16);
            window.disabled = pass == 2;
            let root = draft.child(-1, window);
            let style = kgpui::Style { basis: 70, .. };
            if pass == 0 { let first = draft.child(root, kgpui::div(3, style).on_click(71), "A"); }
            let other = draft.child(root, kgpui::div(4, style).on_click(72), "B");
            if pass > 0 {
                var item = kgpui::div(3, style).on_click(73);
                item.hidden = pass == 3;
                let last = draft.child(root, item, "A");
            }
            let measured = draft.measure_elements() { text, size =>
                assert(text.len == 1 && size == 16);
                kgpui::Size { 12, 18 }
            };
            assert(measured);
        };
        assert(ok && ui.describe_elements(tree, state, a11y) && a11y.generation > generation);
        assert(tree.nodes[1].content.width == 12);
        if pass == 0 {
            tree.set_offset(0, 30);
            let press = kgpui::dispatch(state, tree.targets, kgpui::Input { x: 10, y: 15, down: true, .. });
            assert(state.capture == 3 && state.focus == 3);
        }
        if pass == 1 {
            assert(state.capture == 3 && state.focus == 3 && state.hover == 3 && tree.nodes[0].offset == 30);
            assert(ui.element_action(tree, 3) == 73 && a11y.focus == 3 && a11y.nodes[1].bounds.h == 40);
            for invalid in 5 {
                let rejected = ui.render_elements(tree, state, viewport) { draft =>
                    let root = draft.child(-1, kgpui::div(9));
                    var item = kgpui::div(8);
                    if invalid == 0 { item.id = 9; }
                    if invalid == 1 { item = item.on_click(0); }
                    if invalid == 2 { item = item.hover(kgpui::rgba(kgpui::gray(0), 2)); }
                    if invalid == 3 { item = item.rounded(-1); }
                    let child = draft.child(root, item, "bad");
                    if invalid == 4 { let measured = draft.measure_elements() { text, size => kgpui::Size { -1, 0 } }; }
                };
                assert(!rejected && ui.bytes == "BA" && tree.nodes[0].offset == 30 && state.capture == 3 && state.focus == 3);
            }
            let changed = ui.mount_elements_with(tree, state, viewport) { draft =>
                let extra = draft.add(0, 99, kgpui::Style { .. });
                true
            };
            assert(!changed && tree.nodes.len == 3);
        }
        if pass == 2 { assert(state.capture == 0 && state.focus == 0 && state.hover == 0 && !a11y.nodes[1].enabled); }
        if pass == 3 { assert(a11y.nodes.len == 2 && tree.targets.len == 1 && tree.nodes[0].offset == 0); }
        if pass >= 2 { assert(ui.element_action(tree, 3) == 0); }
    }
    var visits = 0;
    let painted = ui.paint_elements_with(tree, state, scene) { canvas, index, node => visits++; true };
    assert(painted && visits == 2 && scene.bytes == "B" && !ui.paint_elements(tree, state, scene, 9));
    // Two distinct trees with identical revision and node count but different IDs must not match.
    var ui_a = kgpui::Elements { .. };
    var ui_b = kgpui::Elements { .. };
    var tree_a = kgpui::Tree { .. };
    var tree_b = kgpui::Tree { .. };
    var st_a = kgpui::State { .. };
    var st_b = kgpui::State { .. };
    assert(ui_a.render_elements(tree_a, st_a, viewport) { draft =>
        let r = draft.child(-1, kgpui::div(101));
        let c = draft.child(r, kgpui::div(102));
    });
    assert(ui_b.render_elements(tree_b, st_b, viewport) { draft =>
        let r = draft.child(-1, kgpui::div(201));
        let c = draft.child(r, kgpui::div(202));
    });
    assert(tree_a.revision == tree_b.revision && tree_a.nodes.len == tree_b.nodes.len);
    assert(ui_a.paint_elements(tree_a, st_a, scene) && !ui_a.paint_elements(tree_b, st_a, scene));
    print("Declarative elements passed");
}

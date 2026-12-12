import kgpui from "..";
import std;
fn main() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var scene = kgpui::Scene { .. };
    var state = kgpui::State { .. };
    let viewport = kgpui::Rect { 0, 0, 160, 100 };
    for x in 17 {
        for y in 17 {
            let a = (x as f32) / 16;
            let b = (y as f32) / 16;
            let built = ui.render_elements(tree, state, viewport) { draft =>
                let root = draft.child(-1, kgpui::div(1).opacity(a));
                let group = draft.child(root, kgpui::div(2, kgpui::Style { basis: 50, .. }).opacity(b));
                let item = draft.child(group, kgpui::div(3, kgpui::Style { basis: 40, .. }).on_click(7).bg(kgpui::white()).focus_ring(kgpui::gray(0)), "K");
                let sibling = draft.child(root, kgpui::div(4, kgpui::Style { basis: 30, .. }).bg(kgpui::white()));
            };
            assert(built && tree.targets.len == 1);
            state.focus = 3;
            state.keyboard = true;
            let painted = ui.paint_elements_with(tree, state, scene) { canvas, index, node =>
                if index == 2 { canvas.draw(node.mask, node.bounds, kgpui::gray(50), kgpui::Paint.Ellipse); }
                true
            };
            assert(painted && scene.commands.len == 5);
            for j in 4 { assert(scene.commands[j].opacity == a * b); }
            assert(scene.commands[4].opacity == a);
        }
    }
    for bad in [-0.01 as f32, 1.01] {
        let ok = ui.render_elements(tree, state, viewport) { draft =>
            let root = draft.child(-1, kgpui::div(8).opacity(0));
            let invalid = draft.child(root, kgpui::div(9).opacity(bad));
        };
        assert(!ok && tree.nodes.len == 4 && ui.records.len == 4);
    }
    print("289 nested opacity pairs, focus, labels, custom paint, siblings and rollback passed");
}

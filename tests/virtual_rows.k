import kgpui from "..";
import std;
fn main() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var h = kgpui::Heights { .. };
    var list = kgpui::ListState { .. };
    let v = kgpui::Rect { 10, 15, 300, 100 };
    assert(h.reset(12, 25) && list.layout_list(h, v) && list.scroll_by(h, 55));
    list.view.overscan = 1;
    let rendered = ui.render_elements(tree, state, v) { draft =>
        let panel = draft.child(-1, kgpui::div(1));
        let built = draft.virtual_rows(panel, list, h) { body, parent, i =>
            let item = body.child(parent, kgpui::div(10 + i));
            let label = body.child(item, kgpui::div(100 + i, kgpui::Style { basis: 25, .. }).on_click(200 + i), "row");
        };
        assert(built);
    };
    assert(rendered && tree.nodes.len == 15 && tree.nodes[1].bounds.y == -15 && tree.nodes[3].bounds.y == 10);
    assert(tree.nodes[3].bounds.x == 10 && tree.nodes[3].bounds.w == 300);
    assert(tree.targets[1].bounds.h == 0 && tree.targets[2].bounds.h == 20);
    for invalid in 4 {
        let bad = ui.render_elements(tree, state, v) { draft =>
            var e = kgpui::div(2);
            if invalid == 0 { e = e.padding(5, 5); }
            if invalid == 1 { e = e.track_scroll(); }
            let panel = draft.child(-1, e);
            let built = draft.virtual_rows(panel, list, h) { body, parent, i =>
                if invalid == 2 {
                    let a = body.child(parent, kgpui::div(100 + i));
                    let b = body.child(parent, kgpui::div(200 + i));
                }
            };
            assert(!built);
        };
        assert(!bad && tree.nodes[0].id == 1 && ui.records.len == 15);
    }
    print("Virtual row geometry, clipped targets and draft rollback passed");
}

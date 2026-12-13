import kgpui from "..";
import kgpui.browser;
import std;
import os;

fn main() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var semantics = kgpui::Semantics { .. };
    var host = browser::Accessibility { window: 6, .. };
    var html:    u8[>..<]  = [];
    var actions: i64[>..<] = [];
    var expanded = false;
    let replay = args().len > 1;
    for step in 3 {
        let built = ui.render_elements(tree, state, kgpui::Rect { 0, 0, 270, 40 }) { draft =>
            let parent = draft.child(-1, kgpui::div(1).flex());
            let menu = draft.child(parent, kgpui::div(2).w(90).on_click(101).aria_expanded(expanded), "", if expanded { "Less" } else { "More" });
            let buttons = draft.children(parent, [3, 4]) { group, p, i, id =>
                let included = group.when(p, expanded || id == 4) { row, container =>
                    let child = row.child(container, kgpui::div(id).w(90).on_click(100 + id), "", if id == 3 { "Remove" } else { "Save" });
                };
                assert(included);
            };
            assert(buttons);
        };
        assert(built && ui.describe_elements(tree, state, semantics) && host.publish(semantics, html));
        assert((find(html, "Remove") >= 0) == expanded);
        print(html);
        if step == 2 {
            var stale: u8[>..] = [];
            if replay { assert(read_line(stale)); }
            else { stale.append("6 2 3 press"); }
            assert(!host.receive(semantics, stale));
        }
        var line: u8[>..] = [];
        if replay { assert(read_line(line)); }
        else { line.append(str("6 ", step + 1, if step == 2 { " 4 press" } else { " 2 press" })); }
        actions.clear();
        assert(host.receive(semantics, line) && host.drain(semantics, state, actions) == 1 && actions.len == 1);
        let action = ui.element_action(tree, actions[0]);
        if step < 2 { assert(action == 101 && state.focus == 2); expanded = !expanded; }
        else { assert(action == 104 && state.focus == 4); }
    }
}

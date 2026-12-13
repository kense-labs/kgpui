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
    var toggles = kgpui::KeyedState<bool> { .. };
    var store = kgpui::Store<bool> { .. };
    var token = kgpui::Entity<bool> { .. };
    var initialized = 0;
    var expanded = false;
    var toggle = 0;
    var save = 0;
    var remove = 0;
    let replay = args().len > 1;
    for step in 3 {
        let built = toggles.state_frame(store, 6) { items, values =>
            ui.render_elements(tree, state, kgpui::Rect { 0, 0, 270, 40 }) { draft =>
                let parent = draft.child(-1, kgpui::div(1).flex());
                token = draft.use_keyed_state(items, values, parent, "more") { id => initialized++; false };
                let current = values.read(token);
                guard current else { abort("Missing toggle state"); }
                expanded = current;
                let menu = draft.child(parent, draft.keyed(parent, "more").w(90).on_click(101).aria_expanded(expanded), "", if expanded { "Less" } else { "More" });
                let buttons = draft.children(parent, [3, 4]) { group, p, i, id =>
                    let included = group.when(p, expanded || id == 4) { row, container =>
                        let child = row.child(container, row.keyed(container, "command", id).w(90).on_click(100 + id), "", if id == 3 { "Remove" } else { "Save" });
                    };
                    assert(included);
                };
                assert(buttons);
            }
        };
        assert(built && initialized == 1 && ui.describe_elements(tree, state, semantics) && host.publish(semantics, html));
        assert((find(html, "Remove") >= 0) == expanded);
        if step == 0 {
            toggle = ui.lookup_id(0, "more");
            save = ui.lookup_id(0, "command", 4);
            assert(toggle > 0 && save > 0 && toggle != save);
        }
        if step == 1 { remove = ui.lookup_id(0, "command", 3); assert(remove > 0 && remove != save); }
        assert(ui.lookup_id(0, "more") == toggle && ui.lookup_id(0, "command", 4) == save);
        print(html);
        if step == 2 {
            var stale: u8[>..] = [];
            if replay { assert(read_line(stale)); }
            else { stale.append(str("6 2 ", remove, " press")); }
            assert(!host.receive(semantics, stale));
        }
        var line: u8[>..] = [];
        if replay { assert(read_line(line)); }
        else { line.append(str("6 ", step + 1, " ", if step == 2 { save } else { toggle }, " press")); }
        actions.clear();
        assert(host.receive(semantics, line) && host.drain(semantics, state, actions) == 1 && actions.len == 1);
        let action = ui.element_action(tree, actions[0]);
        if step < 2 {
            assert(action == 101 && state.focus == toggle);
            let changed = store.change(token) { value => value = !value; };
            var views: i64[>..<] = [];
            store.flush(views);
            assert(changed && views == [6]);
        }
        else { assert(action == 104 && state.focus == save); }
    }
}

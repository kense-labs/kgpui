import kgpui from "..";
import std;
fn main() {
    scopes();
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var s = kgpui::Semantics { .. };
    let view = kgpui::Rect { 0, 0, 320, 300 };
    let built = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, kgpui::div(1));
        let list = draft.child(root, kgpui::div(2).role(kgpui::Role.ListBox).track_focus().aria_expanded(true).h(100));
        let group = draft.child(list, kgpui::div(3).role(kgpui::Role.Group).h(100));
        let row = draft.child(group, kgpui::div(4).role(kgpui::Role.ListBoxOption).aria_selected(true).aria_level(2).aria_position_in_set(2).aria_size_of_set(9).aria_active_descendant().h(50).on_click(77, false), "Second");
        assert(draft.aria_label(row, "第二项") && draft.aria_description(row, "Open file") && draft.aria_keyshortcuts(row, "Control+O"));
        let slider = draft.child(root, kgpui::div(5).role(kgpui::Role.Slider).h(70).aria_numeric_value(0.125).aria_min_numeric_value(-1).aria_max_numeric_value(1).aria_numeric_value_step(0.125));
        assert(draft.aria_value(slider, "12.5%"));
        let toggle = draft.child(root, kgpui::div(6).role(kgpui::Role.CheckBox).aria_toggled(kgpui::Toggled.Mixed).h(50).on_click(66));
        let other = draft.child(root, kgpui::div(7).role(kgpui::Role.Tab).aria_selected(false).aria_active_descendant().h(40), "Unrelated");
        assert(draft.aria_label(other, ""));
    };
    assert(built);
    state.focus = 2;
    assert(ui.describe_elements(tree, state, s) && s.nodes.len == 7);
    assert(s.focus == 2 && s.reported_focus() == 4 && state.focus == 2);
    let row = s.nodes[3];
    assert(row.role == kgpui::Role.ListBoxOption && row.parent == 2 && row.aria.level == 2 && row.aria.selected == 1);
    assert(row.aria.position == 2 && row.aria.set_size == 9 && s.nodes[1].aria.expanded == 1);
    assert(s.bytes[row.name..row.value] == "第二项" && s.bytes[row.end..row.help_end] == "Open file" && s.bytes[row.help_end..row.keys_end] == "Control+O");
    let slider = s.nodes[4];
    assert(slider.aria.number == 0.125 && slider.aria.step == 0.125 && s.bytes[slider.value..slider.end] == "12.5%");
    assert(s.nodes[5].checked == 2 && s.nodes[6].aria.selected == 0 && s.nodes[6].value == s.nodes[6].name);
    assert(row.role.pressable() && !row.focusable && s.nodes[5].focusable);
    s.focus = 2;
    s.nodes[3].busy = true;
    assert(s.reported_focus() == 2);
    let e = kgpui::div(1);
    for invalid in [e.aria_level(0), e.aria_position_in_set(3).aria_size_of_set(2), e.aria_numeric_value_step(0), e.aria_max_numeric_value(1).aria_numeric_value(2)] {
        let ok = ui.render_elements(tree, state, view) { draft => let root = draft.child(-1, invalid); };
        assert(!ok && ui.records.len == 7 && tree.nodes.len == 7);
    }
    let bad = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, e);
        assert(!draft.aria_label(root, [255 as u8]));
    };
    assert(!bad && ui.describe_elements(tree, state, s) && s.nodes.len == 7);
    print("ARIA labels, descriptions, mixed toggles, ranges, active descendants and rejected drafts passed");
}

// Root, two lists and two options in each list. Insert lists before the
// options to ensure traversal never relies on contiguous sibling subtrees.
fn scopes() {
    var s = kgpui::Semantics { .. };
    let parents = [-1, 0, 0, 1, 2, 1, 2];
    let bounds = kgpui::Rect { 0, 0, 20, 20 };
    for claims in 16 {
        for busy in 128 {
            s.begin_semantics();
            for i in parents.len {
                let active = i >= 3 && (claims & (1 << (i - 3))) != 0;
                let locked = (busy & (1 << i)) != 0;
                let node = kgpui::SemanticNode { id: i + 1, parent: parents[i], role: kgpui::Role.Group, bounds: bounds,
                    enabled: true, focusable: i < 3, busy: locked, aria: kgpui::Aria { active_descendant: active, .. }, .. };
                assert(s.add_semantic(node, "") == i);
            }
            for owner in 5 {
                s.focus = owner;
                var expected = 0;
                if owner >= 1 && owner <= 3 && (busy & 1) == 0 && (busy & (1 << (owner - 1))) == 0 {
                    expected = owner;
                    for j in 4 {
                        let list = 2 + j % 2;
                        if owner != 1 && owner != list { continue; }
                        if (claims & (1 << j)) != 0 && (busy & (1 << (list - 1))) == 0 && (busy & (1 << (j + 3))) == 0 {
                            expected = 4 + j;
                            break;
                        }
                    }
                }
                assert(s.reported_focus() == expected && s.focus == owner);
            }
        }
    }
}

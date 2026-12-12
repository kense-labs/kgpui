import kgpui from "..";
fn main() {
    var s = kgpui::Semantics { .. };
    var state = kgpui::State { .. };
    var e = kgpui::Editor { .. };
    let bounds = kgpui::Rect { 0, 0, 100, 100 };
    let root = kgpui::SemanticNode { id: 1, parent: -1, role: kgpui::Role.Window, bounds: bounds, enabled: true, .. };
    let button = kgpui::SemanticNode { id: 2, parent: 0, role: kgpui::Role.Button, bounds: kgpui::Rect { -5, 0, 40, 40 }, enabled: true, focusable: true, .. };
    s.begin_semantics();
    assert(s.add_semantic(root, "App") == 0 && s.add_semantic(button, "Run") == 1);
    assert(s.add_semantic(button, "Duplicate") == -1);
    let hit = s.semantic_hit(1, 10);
    assert(hit.id == 2 && s.semantic_hit(-1, 10).id == 0 && s.press_semantic(hit, state) == 2 && state.focus == 2);
    assert(e.load_text("a👩‍💻b") && e.select_range(1, 2));
    assert(s.describe_field(0, 3, kgpui::Rect { 0, 50, 90, 40 }, "Title", e) == 2);
    assert(s.nodes[0].first == 1 && s.nodes[1].next == 2 && s.nodes[0].last == 2 && s.nodes[2].cursor == 6);
    let field = s.semantic_hit(20, 70);
    assert(s.focus_semantic(field, state) && state.keyboard && state.focus == 3);
    assert(!s.focus_semantic(s.semantic_hit(99, 99), state) && state.focus == 3);
    assert(!s.edit_semantic(field, e, "X", 0, 2) && e.history.len == 0);
    assert(s.edit_semantic(field, e, "a👩‍💻x", 4, 2) && e.selection.anchor == 2 && e.selection.cursor == 1);
    assert(!s.edit_semantic(field, e, "stale", 0, 0) && e.undo() && e.text == "a👩‍💻b");
    s.begin_semantics();
    assert(s.add_semantic(root, "App") == 0 && s.add_semantic(button, "Replace") == 1);
    assert(s.press_semantic(hit, state) == 0 && !s.focus_semantic(hit, state));
    s.nodes[1].busy = true;
    assert(s.press_semantic(s.semantic_hit(1, 10), state) == 0);
}

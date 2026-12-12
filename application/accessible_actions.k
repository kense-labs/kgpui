namespace kgpui;

fn press_semantic(s: Semantics&, target: SemanticTarget, state: State&) -> i64 {
    let i = s.actionable(target);
    if i < 0 { return 0; }
    let n = s.nodes[i];
    if n.role != Role.Button && n.role != Role.Switch && n.role != Role.CheckBox && n.role != Role.Link { return 0; }
    if n.focusable { state.focus = n.id; state.keyboard = true; s.focus = n.id; }
    n.id
}
// Host offsets are UTF-16. Validate them before altering text or undo history.
fn edit_semantic(s: Semantics&, target: SemanticTarget, e: Editor&, text: const u8[:], anchor: i64, cursor: i64) -> bool {
    let i = s.actionable(target);
    if i < 0 { return false; }
    let n = s.nodes[i];
    if (n.role != Role.TextField && n.role != Role.TextArea) || n.revision != e.revision || e.text != s.bytes[n.value..n.end] { return false; }
    e.replace_utf16(text, anchor, cursor)
}

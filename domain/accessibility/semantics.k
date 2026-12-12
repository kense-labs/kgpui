namespace kgpui;
import dictionary;
import math;

// A snapshot owns its UTF-8 bytes. An action is addressed to one snapshot,
// so recycling an ID cannot accidentally route an old action to a new view.
enum Role { Window, Group, Button, Switch, CheckBox, TextField, TextArea, Label, List, ListItem, Link, Dialog }
fn pressable(role: Role) -> bool {
    role == Role.Button || role == Role.Switch || role == Role.CheckBox || role == Role.Link
}
fn editable(role: Role) -> bool { role == Role.TextField || role == Role.TextArea }
struct SemanticNode {
    id:   i64, parent: i64, first: i64                                                 = -1, last: i64 = -1, next: i64 = -1,
    role: Role, bounds: Rect, enabled: bool, focusable: bool, busy: bool, checked: i64 = -1,
    name: i64, value: i64, end: i64, revision: i64, anchor: i64, cursor: i64,
}
struct SemanticTarget { generation: i64, id: i64 }
root struct Semantics {
    generation: i64, focus: i64, nodes: SemanticNode[>..<], bytes: u8[>..<],
    ids:        dictionary<i64, i64>,
}
fn begin_semantics(s: Semantics&, focus: i64 = 0) {
    s.generation++;
    s.nodes.clear();
    s.bytes.clear();
    s.ids.clear();
    s.focus = focus;
}
fn add_semantic(s: Semantics&, node: SemanticNode, label: const u8[:], value: const u8[:] = "") -> i64 {
    let i = s.nodes.len;
    if s.generation == 0 || node.id <= 0 || s.ids.contains(node.id) || node.parent >= i || node.parent < -1 ||
        (i == 0) != (node.parent == -1) || !valid_utf8(label) || !valid_utf8(value) || node.checked < -1 || node.checked > 1 { return -1; }
    var n = node;
    let r = n.bounds;
    if r.w <= 0 || r.h <= 0 || !is_finite(r.x + r.w) || !is_finite(r.y + r.h) { return -1; }
    n.first = -1; n.last = -1; n.next = -1;
    if n.parent >= 0 {
        let parent = s.nodes[n.parent];
        n.bounds = intersection(parent.bounds, r);
        if n.bounds.w <= 0 || n.bounds.h <= 0 { return -1; }
        n.enabled = n.enabled && parent.enabled && !parent.busy;
        if parent.last >= 0 { s.nodes[parent.last].next = i; }
        else { s.nodes[n.parent].first = i; }
        s.nodes[n.parent].last = i;
    }
    n.name = s.bytes.len;
    s.bytes.append(label);
    n.value = s.bytes.len;
    s.bytes.append(value);
    n.end = s.bytes.len;
    let added = s.ids.insert(n.id, i);
    s.nodes.push(n);
    i
}
fn describe_field(s: Semantics&, parent: i64, id: i64, bounds: Rect, label: const u8[:], e: Editor&, multiline: bool = false, enabled: bool = true) -> i64 {
    if e.units.len == 0 { return -1; }
    let n = SemanticNode { id: id, parent: parent, role: if multiline { Role.TextArea } else { Role.TextField }, bounds: bounds,
           enabled: enabled, focusable: true, revision: e.revision, anchor: e.utf16_offset(e.selection.anchor), cursor: e.utf16_offset(e.selection.cursor), .. };
    s.add_semantic(n, label, e.text)
}
fn semantic_hit(s: Semantics&, x: f32, y: f32) -> SemanticTarget {
    var i = s.nodes.len;
    while i > 0 {
        i--;
        if s.nodes[i].bounds.inside(x, y) { return SemanticTarget { s.generation, s.nodes[i].id }; }
    }
    SemanticTarget { .. }
}
fn actionable(s: Semantics&, target: SemanticTarget) -> i64 {
    if target.generation != s.generation { return -1; }
    let found = s.ids.get(target.id);
    guard found else { return -1; }
    let i: i64 = found;
    let n = s.nodes[i];
    if n.enabled && !n.busy { i } else { -1 }
}

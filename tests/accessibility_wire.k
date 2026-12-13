import kgpui from "..";
import kgpui.windows;
import gfx;
import binary;
import std;

fn snapshot() {
    var s = kgpui::Semantics { .. };
    s.begin_semantics(2);
    let bounds = kgpui::Rect { 0, 0, 160, 100 };
    let roles = [
        kgpui::Role.Window, kgpui::Role.Group, kgpui::Role.Button, kgpui::Role.Switch, kgpui::Role.CheckBox,
        kgpui::Role.TextField, kgpui::Role.TextArea, kgpui::Role.Label, kgpui::Role.List, kgpui::Role.ListItem,
        kgpui::Role.Link, kgpui::Role.Dialog, kgpui::Role.Alert, kgpui::Role.Article, kgpui::Role.Cell,
        kgpui::Role.ColumnHeader, kgpui::Role.ComboBox, kgpui::Role.Feed, kgpui::Role.Figure, kgpui::Role.Form,
        kgpui::Role.Grid, kgpui::Role.GridCell, kgpui::Role.Heading, kgpui::Role.Image, kgpui::Role.ListBox,
        kgpui::Role.ListBoxOption, kgpui::Role.Menu, kgpui::Role.MenuItem, kgpui::Role.MenuItemRadio, kgpui::Role.Meter,
        kgpui::Role.MultilineTextInput, kgpui::Role.Navigation, kgpui::Role.Paragraph, kgpui::Role.ProgressIndicator, kgpui::Role.RadioButton,
        kgpui::Role.RadioGroup, kgpui::Role.Region, kgpui::Role.Row, kgpui::Role.RowGroup, kgpui::Role.RowHeader,
        kgpui::Role.Slider, kgpui::Role.SpinButton, kgpui::Role.Splitter, kgpui::Role.Status, kgpui::Role.Tab,
        kgpui::Role.TabList, kgpui::Role.TabPanel, kgpui::Role.Table, kgpui::Role.Timer, kgpui::Role.Toolbar,
        kgpui::Role.Tree, kgpui::Role.TreeGrid, kgpui::Role.TreeItem, kgpui::Role.MenuItemCheckBox, kgpui::Role.TextInput,
        kgpui::Role.SearchInput,
    ];
    for i in roles.len {
        let id = if i == 0 { 4294967297 } else { i + 1 };
        let aria = kgpui::Aria { 0, 1, i == 2, 2, 4, 5, true, true, true, true, 0.1234567890123, -1, 1, 0.0625 };
        let n = kgpui::SemanticNode { id: id, parent: if i == 0 { -1 } else { 0 }, role: roles[i], bounds: bounds,
            enabled: true, focusable: i > 0, busy: i == 4, checked: if i == 3 { 2 } else { -1 }, anchor: 3, cursor: 1, aria: aria, .. };
        assert(s.add_semantic(n, "导航", "a😀b", "说明", "⌘F") == i);
    }
    var data: u8[>..] = [];
    assert(windows::encode_accessibility(s, data));
    var draft = kgpui::Semantics { .. };
    for i in data.len { assert(!windows::decode_accessibility(data[..i], 1, draft)); }
    assert(windows::decode_accessibility(data, 77, draft));
    assert(draft.focus == 2 && draft.generation == 77 && draft.bytes == s.bytes && draft.nodes.len == roles.len);
    for i in roles.len {
        let n = draft.nodes[i];
        assert(n.id == s.nodes[i].id && n.role == roles[i] && n.parent == s.nodes[i].parent && n.busy == s.nodes[i].busy);
        assert(n.aria == s.nodes[i].aria && n.help_end == s.nodes[i].help_end && n.keys_end == s.nodes[i].keys_end);
        assert(n.checked == s.nodes[i].checked && n.anchor == 3 && n.cursor == 1);
    }
    // Corrupt parent, role, flags, checkbox state, offsets and UTF-8.
    for pos in [20, 24, 25, 26, 43, 47, 51, 55, 59, 60, 61, 65, 69, 73, 106, 110, 114] {
        let old = data[pos];
        data[pos] = 255;
        assert(!windows::decode_accessibility(data, 78, draft));
        data[pos] = old;
    }
    s.nodes[1].checked = 3;
    var invalid: u8[>..] = [];
    assert(!windows::encode_accessibility(s, invalid));
    data.push(0);
    assert(!windows::decode_accessibility(data, 78, draft));
    print(data.len - 1, " truncated snapshots rejected, all roles round-tripped");
}
fn frame() {
    var batch = windows::InputBatch { accessible: true, ax_version: 9, .. };
    var surface = windows::Surface { ax_version: 9, ax_generation: 3, .. };
    assert(batch.append_mark("拼", 1, 0));
    let target = kgpui::SemanticTarget { 9, 4294967299 };
    batch.ax_bytes.append("A😀B");
    batch.ax_events.push(kgpui::AccessibleRequest { target: target, kind: kgpui::AccessibleAction.Press, .. });
    batch.ax_events.push(kgpui::AccessibleRequest { target: target, kind: kgpui::AccessibleAction.Value, end: batch.ax_bytes.len, .. });
    batch.ax_events.push(kgpui::AccessibleRequest { target: target, kind: kgpui::AccessibleAction.Select, range: kgpui::Utf16Range { 1, 3 }, .. });
    batch.ax_events.push(kgpui::AccessibleRequest { target: target, kind: kgpui::AccessibleAction.Increment, .. });
    batch.ax_events.push(kgpui::AccessibleRequest { target: target, kind: kgpui::AccessibleAction.Decrement, .. });
    batch.ax_events.push(kgpui::AccessibleRequest { target: target, kind: kgpui::AccessibleAction.Number, number: -1.1234567890123, .. });
    var data: u8[>..] = [];
    for v in [120, 90, 1] { binary::write_f32le(data, v); }
    data.push(1);
    windows::put(data, 1);
    binary::write_i64le(data, 8);
    data.push(1);
    windows::put(data, 1);
    windows::write_event(data, batch.events[0]);
    windows::put(data, 1);
    windows::put(data, 2);
    batch.write_marks(data);
    let offset = data.len;
    assert(batch.write_accessibility(data));
    for i in data.len { assert(!surface.decode_frame(data[..i])); }
    assert(surface.decode_frame(data));
    assert(surface.menu_events.len == 1 && surface.mark_bytes == "拼" && surface.ax_events.len == 6);
    assert(surface.ax_events[0].target.id == target.id && surface.ax_events[0].target.generation == 3);
    assert(surface.ax_bytes == batch.ax_bytes && surface.ax_events[2].range.cursor == 3);
    assert(surface.ax_events[3].kind == kgpui::AccessibleAction.Increment && surface.ax_events[4].kind == kgpui::AccessibleAction.Decrement);
    assert(surface.ax_events[5].kind == kgpui::AccessibleAction.Number && surface.ax_events[5].number == -1.1234567890123);
    data[offset] = 8;
    assert(surface.decode_frame(data) && surface.ax_events.len == 0 && surface.ax_bytes.len == 0);
    data[offset] = 9;
    for pos in [offset + 11, offset + 20, offset + 33, offset + 34, data.len - 36, data.len - 9, data.len - 1] {
        let old = data[pos];
        data[pos] = 255;
        assert(!surface.decode_frame(data) && surface.ax_events.len == 0);
        data[pos] = old;
    }
    data.push(0);
    assert(!surface.decode_frame(data) && surface.ax_events.len == 0);
    print(data.len - 1, " truncated reports rejected, stale requests dropped");
}
fn main() {
    snapshot();
    frame();
}

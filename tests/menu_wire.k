import kgpui from "..";
import kgpui.windows;
import std;
import binary;
import gfx;

fn codec() {
    var source = kgpui::MenuBar { .. };
    let top = source.add_menu(-1, "应用");
    let child = source.add_menu(top, "Edit");
    assert(source.add_separator(top) == 2 && source.add_services(top, "Services") == 3);
    let roles = [kgpui::MenuRole.Custom, kgpui::MenuRole.Cut, kgpui::MenuRole.Copy, kgpui::MenuRole.Paste, kgpui::MenuRole.SelectAll, kgpui::MenuRole.Undo, kgpui::MenuRole.Redo];
    for i in roles.len {
        let opts = kgpui::MenuOptions { checked: i % 2 == 0, disabled: i % 3 == 0, role: roles[i], modifiers: i + 1 };
        assert(source.add_menu_action(child, "中文👋", 900 + i, "x", opts) == i + 4);
    }
    var encoded: u8[>..] = [];
    var dock = kgpui::MenuBar { dock: true, .. };
    assert(dock.add_menu_action(-1, "New", 1) == 0 && !windows::encode_menu(dock, encoded) && encoded.len == 0);
    var decoded = kgpui::MenuBar { .. };
    assert(windows::encode_menu(source, encoded) && windows::decode_menu(encoded, decoded));
    assert(decoded.bytes == source.bytes && decoded.items.len == source.items.len && decoded.items[5].action == 6);
    var again: u8[>..] = [];
    assert(windows::encode_menu(decoded, again) && again == encoded);
    for n in encoded.len {
        assert(!windows::decode_menu(encoded[..n], decoded));
        assert(decoded.bytes == source.bytes && decoded.items[5].action == 6);
    }
    for offset in [0, 4, 8, 9, 10, 11, 12, 16, 20] {
        let old = encoded[offset];
        encoded[offset] = 255;
        assert(!windows::decode_menu(encoded, decoded));
        encoded[offset] = old;
    }
    encoded.push(0);
    assert(!windows::decode_menu(encoded, decoded));
    print(encoded.len - 1, " truncated menus rejected without replacing the snapshot");
}
fn frame() {
    var s = windows::Surface { .. };
    var app = kgpui::App<i64> { .. };
    s.owner = app.open_window(1);
    s.menu_route = kgpui::MenuRoute { s.owner, 9 };
    s.menu_map.push(0);
    s.menu_map.push(993);
    var data: u8[>..] = [];
    for v in [128, 96, 1] { binary::write_f32le(data, v); }
    data.push(1);
    windows::put(data, 1);
    binary::write_i64le(data, 9);
    data.push(1);
    windows::put(data, 2);
    windows::write_event(data, gfx::Event { kind: gfx::EVENT_KEY, .. });
    for v in [0, 1, 1, 2] { windows::put(data, v); }
    for n in data.len { assert(!s.decode_frame(data[..n])); }
    assert(s.decode_frame(data));
    s.resolve_menus(app);
    assert(s.menu_opened && s.menu_events.len == 2 && s.menu_events[0].id == 0 && s.menu_events[1].id == 993);
    data[17] = 8;
    assert(s.decode_frame(data));
    s.resolve_menus(app);
    assert(!s.menu_opened && s.menu_events.len == 0);
    data[17] = 9;
    data[12] = 0;
    assert(s.decode_frame(data));
    s.resolve_menus(app);
    assert(!s.menu_opened && s.menu_events.len == 0);
    for flags in [2, 64, 138, 140, 144, 255] {
        data[12] = flags as u8;
        assert(!s.decode_frame(data));
    }
    data[12] = 135;
    assert(s.decode_frame(data) && s.visibility.minimized && s.visibility.occluded && !s.focused);
    data[12] = 137;
    assert(s.decode_frame(data) && s.resumed && s.focused && !s.visibility.suspended());
    data[12] = 1;
    data[data.len - 8] = 2;
    assert(!s.decode_frame(data));
    data[data.len - 8] = 0;
    data[data.len - 16] = 1;
    assert(!s.decode_frame(data));
    data[data.len - 16] = 0;
    data[data.len - 4] = 0;
    assert(!s.decode_frame(data));
    print("Frame order, menu generation, focus and disabled item checks passed");
}
fn main() {
    codec();
    frame();
}

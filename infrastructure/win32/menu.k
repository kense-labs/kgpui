namespace win32;
import ffi;

let MF_STRING:    u64 = 0;
let MF_GRAYED:    u64 = 1;
let MF_CHECKED:   u64 = 8;
let MF_POPUP:     u64 = 16;
let MF_SEPARATOR: u64 = 0x800;

// Maps Win32 16-bit WM_COMMAND IDs (1..65535) bijectively to full 64-bit kgpui
// action IDs so actions > 65535 never silently truncate or collide in LOWORD(wParam).
root struct Win32Menu {
    hmenu:           u64,
    command_actions: i64[>..<],
}

fn destroy_win32_menu(hmenu: u64) -> bool {
    if !load_win32() || hmenu == 0 { return false; }
    win_i32_1(system.destroy_menu, hmenu) != 0
}

fn destroy_win32_menu_mapped(menu: Win32Menu&) -> bool {
    let h = menu.hmenu;
    menu.hmenu = 0;
    menu.command_actions.clear();
    destroy_win32_menu(h)
}

fn resolve_win32_command(menu: Win32Menu&, cmd_id: i64) -> i64 {
    if cmd_id < 1 || cmd_id > menu.command_actions.len { return 0; }
    menu.command_actions[cmd_id - 1]
}

fn menu_item_count(hmenu: u64) -> i64 {
    if !load_win32() || hmenu == 0 || system.menu_item_count == 0 { return -1; }
    win_i32_1(system.menu_item_count, hmenu)
}

// Materialize a validated kgpui::MenuBar into a Win32Menu with 16-bit WM_COMMAND mapping.
fn build_win32_menu_mapped(bar: kgpui::MenuBar&, out: Win32Menu&) -> bool {
    if out.hmenu != 0 { let ignored = destroy_win32_menu_mapped(out); }
    if !load_win32() || !bar.valid_menu() { return false; }
    let root = if bar.dock { win_u64_0(system.create_popup) } else { win_u64_0(system.create_menu) };
    if root == 0 { return false; }
    var handles: u64[>..<] = [];
    handles.resize(bar.items.len, 0);
    var wide: u8[>..] = [];
    for i in bar.items.len {
        let item = bar.items[i];
        let parent_menu = if item.parent < 0 { root } else { handles[item.parent] };
        if parent_menu == 0 { out.command_actions.clear(); let ignored = destroy_win32_menu(root); return false; }
        match item.kind {
            Separator => {
                if win_i32_4(system.append_menu_w, parent_menu, MF_SEPARATOR, 0, 0) == 0 {
                    out.command_actions.clear();
                    let ignored = destroy_win32_menu(root);
                    return false;
                }
            },
            Submenu => {
                let sub = win_u64_0(system.create_popup);
                if sub == 0 || !utf8_to_utf16le(bar.bytes[item.start..item.end], wide) {
                    if sub != 0 { let ignored = destroy_win32_menu(sub); }
                    out.command_actions.clear();
                    let ignored = destroy_win32_menu(root);
                    return false;
                }
                var flags = MF_POPUP;
                if item.options.disabled { flags |= MF_GRAYED; }
                if win_i32_4(system.append_menu_w, parent_menu, flags, sub, ffi::slice_ptr(wide)) == 0 {
                    let ignored = destroy_win32_menu(sub);
                    out.command_actions.clear();
                    let ignored = destroy_win32_menu(root);
                    return false;
                }
                handles[i] = sub;
            },
            Action => {
                if out.command_actions.len >= 65535 || !utf8_to_utf16le(bar.bytes[item.start..item.end], wide) {
                    out.command_actions.clear();
                    let ignored = destroy_win32_menu(root);
                    return false;
                }
                out.command_actions.push(item.action);
                let cmd_id = out.command_actions.len as u64;
                var flags = MF_STRING;
                if item.options.disabled { flags |= MF_GRAYED; }
                if item.options.checked { flags |= MF_CHECKED; }
                if win_i32_4(system.append_menu_w, parent_menu, flags, cmd_id, ffi::slice_ptr(wide)) == 0 {
                    out.command_actions.clear();
                    let ignored = destroy_win32_menu(root);
                    return false;
                }
            },
            Services => {},
        }
    }
    out.hmenu = root;
    true
}

// Materialize a validated kgpui::MenuBar into a raw HMENU (rejects actions > 65535
// to prevent silent Win32 16-bit WM_COMMAND truncation; use build_win32_menu_mapped for 64-bit IDs).
fn build_win32_menu(bar: kgpui::MenuBar&) -> u64 {
    if !load_win32() || !bar.valid_menu() { return 0; }
    for item in bar.items {
        match item.kind {
            Action => { if item.action <= 0 || item.action > 65535 { return 0; } },
            _ => {},
        }
    }
    let root = if bar.dock { win_u64_0(system.create_popup) } else { win_u64_0(system.create_menu) };
    if root == 0 { return 0; }
    var handles: u64[>..<] = [];
    handles.resize(bar.items.len, 0);
    var wide: u8[>..] = [];
    for i in bar.items.len {
        let item = bar.items[i];
        let parent_menu = if item.parent < 0 { root } else { handles[item.parent] };
        if parent_menu == 0 { let ignored = destroy_win32_menu(root); return 0; }
        match item.kind {
            Separator => {
                if win_i32_4(system.append_menu_w, parent_menu, MF_SEPARATOR, 0, 0) == 0 {
                    let ignored = destroy_win32_menu(root);
                    return 0;
                }
            },
            Submenu => {
                let sub = win_u64_0(system.create_popup);
                if sub == 0 || !utf8_to_utf16le(bar.bytes[item.start..item.end], wide) {
                    if sub != 0 { let ignored = destroy_win32_menu(sub); }
                    let ignored = destroy_win32_menu(root);
                    return 0;
                }
                var flags = MF_POPUP;
                if item.options.disabled { flags |= MF_GRAYED; }
                if win_i32_4(system.append_menu_w, parent_menu, flags, sub, ffi::slice_ptr(wide)) == 0 {
                    let ignored = destroy_win32_menu(sub);
                    let ignored = destroy_win32_menu(root);
                    return 0;
                }
                handles[i] = sub;
            },
            Action => {
                if !utf8_to_utf16le(bar.bytes[item.start..item.end], wide) {
                    let ignored = destroy_win32_menu(root);
                    return 0;
                }
                var flags = MF_STRING;
                if item.options.disabled { flags |= MF_GRAYED; }
                if item.options.checked { flags |= MF_CHECKED; }
                if win_i32_4(system.append_menu_w, parent_menu, flags, item.action as u64, ffi::slice_ptr(wide)) == 0 {
                    let ignored = destroy_win32_menu(root);
                    return 0;
                }
            },
            Services => {},
        }
    }
    root
}

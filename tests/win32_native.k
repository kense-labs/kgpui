import kgpui from "..";
import kgpui.win32;
import std;

fn check_utf16(sample: const u8[:]) {
    var wide: u8[>..] = [];
    var back: u8[>..] = [];
    assert(win32::utf8_to_utf16le(sample, wide));
    assert(wide.len >= 2 && wide[wide.len - 1] == 0 && wide[wide.len - 2] == 0);
    assert(win32::utf16le_to_utf8(wide, back));
    assert(back == sample);
}

fn main() {
    // 1) Pure UTF-8 <-> UTF-16LE codec checks (BMP, CJK, emoji surrogate pairs, invalid surrogates).
    check_utf16("");
    check_utf16("kgpui Windows");
    check_utf16("café naïve");
    check_utf16("中文测试 — Win32");
    check_utf16("Rocket 🚀✨ OK");
    var back: u8[>..] = [];
    // Reject unpaired high surrogate 0xD800 and unpaired low surrogate 0xDC00.
    assert(!win32::utf16le_to_utf8([0x00, 0xd8, 0x00, 0x00], back));
    assert(!win32::utf16le_to_utf8([0x00, 0xdc, 0x00, 0x00], back));

    // 2) Load native user32.dll & kernel32.dll on Windows.
    assert(win32::load_win32());

    // 3) Live Win32 clipboard roundtrip with sequence-number concurrency guard & restoration.
    var saved = kgpui::ClipboardItem { .. };
    let had_saved = win32::read_clipboard_text(saved);

    let seq0 = win32::clipboard_sequence();
    var item = kgpui::ClipboardItem { .. };
    assert(item.add_entry(kgpui::ClipboardKind.Text, "kgpui Win32 剪贴板 🚀"));
    assert(win32::write_clipboard_if_unchanged(seq0, item));
    let seq1 = win32::clipboard_sequence();
    assert(seq1 != seq0);
    // Stale expected_seq0 must be rejected!
    assert(!win32::write_clipboard_if_unchanged(seq0, item));

    var readback = kgpui::ClipboardItem { .. };
    assert(win32::read_clipboard_text(readback));
    assert(readback.entries.len == 1);
    let e = readback.entries[0];
    assert(readback.bytes[e.start..e.end] == "kgpui Win32 剪贴板 🚀");
    // Unconditional write_clipboard_text also succeeds.
    assert(win32::write_clipboard_text(item));

    // Restore original clipboard cleanly if it held text.
    if had_saved { let ignored = win32::write_clipboard_text(saved); }

    // 4) Live Win32 primary display bounds & DPI + desktop HWND visibility/geometry.
    let disp = win32::primary_display_info();
    assert(disp.valid_display() && disp.primary && disp.bounds.w > 0 && disp.bounds.h > 0 && disp.content_scale > 0);
    let desk = win32::win_u64_0(win32::system.desktop_window);
    assert(desk != 0);
    let vis = win32::window_visibility_hwnd(desk);
    assert(vis.known && !vis.minimized);
    let geom = win32::window_geometry_hwnd(desk);
    assert(geom.valid_geometry() && geom.bounds.w > 0 && geom.bounds.h > 0);
    // Invalid HWND returns unknown / empty safely.
    assert(!win32::window_visibility_hwnd(0).known && !win32::window_geometry_hwnd(0).valid_geometry());

    // 5) Live Win32 native HMENU construction & teardown from kgpui::MenuBar.
    var bar = kgpui::MenuBar { .. };
    let file_menu = bar.add_menu(-1, "File");
    assert(file_menu >= 0);
    assert(bar.add_menu_action(file_menu, "Save", 101, "s", kgpui::MenuOptions { checked: true, modifiers: kgpui::MENU_CONTROL, .. }) >= 0);
    assert(bar.add_separator(file_menu) >= 0);
    assert(bar.add_menu_action(file_menu, "Disabled", 102, "", kgpui::MenuOptions { disabled: true, .. }) >= 0);
    let edit_menu = bar.add_menu(-1, "Edit");
    assert(edit_menu >= 0);
    assert(bar.add_menu_action(edit_menu, "Copy", 201) >= 0);

    let hmenu = win32::build_win32_menu(bar);
    assert(hmenu != 0 && win32::menu_item_count(hmenu) == 2);
    assert(win32::destroy_win32_menu(hmenu));
    assert(!win32::destroy_win32_menu(0) && win32::menu_item_count(0) == -1);
    // Dock/popup menu with disabled submenu and Services placeholder.
    var dock = kgpui::MenuBar { dock: true, .. };
    let dsub = dock.add_menu(-1, "More", true);
    assert(dsub >= 0 && dock.add_menu_action(dsub, "Open", 301) >= 0);
    let hpop = win32::build_win32_menu(dock);
    assert(hpop != 0 && win32::menu_item_count(hpop) == 1 && win32::destroy_win32_menu(hpop));
    var svc = kgpui::MenuBar { .. };
    let sm = svc.add_menu(-1, "App");
    assert(sm >= 0 && svc.add_services(sm, "Services") >= 0);
    let hsvc = win32::build_win32_menu(svc);
    assert(hsvc != 0 && win32::destroy_win32_menu(hsvc));

    // 6) 64-bit action IDs (> 65535): raw build_win32_menu rejects silent 16-bit truncation,
    // while build_win32_menu_mapped maps 16-bit WM_COMMAND IDs bijectively back to 64-bit actions.
    var big = kgpui::MenuBar { .. };
    let bm = big.add_menu(-1, "Big");
    assert(bm >= 0);
    assert(big.add_menu_action(bm, "HighA", 1000001) >= 0);
    assert(big.add_menu_action(bm, "HighB", 4503599627370497) >= 0);
    assert(win32::build_win32_menu(big) == 0);
    var mapped = win32::Win32Menu { .. };
    assert(win32::build_win32_menu_mapped(big, mapped));
    assert(win32::resolve_win32_command(mapped, 1) == 1000001);
    assert(win32::resolve_win32_command(mapped, 2) == 4503599627370497);
    assert(win32::resolve_win32_command(mapped, 0) == 0 && win32::resolve_win32_command(mapped, 3) == 0);
    // Rebuilding over an active Win32Menu cleanly destroys the previous HMENU.
    assert(win32::build_win32_menu_mapped(bar, mapped));
    assert(win32::destroy_win32_menu_mapped(mapped) && mapped.hmenu == 0);

    print("Win32 native UTF-16, clipboard sequence guard, display/geometry, visibility and HMENU passed");
}

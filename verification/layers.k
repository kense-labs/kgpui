import os;
import std;

fn starts(s: const u8[:], prefix: const u8[:]) -> bool {
    s.len >= prefix.len && s[..prefix.len] == prefix
}
// The module composition files own cross-context dependencies. Leaf files
// can use their context and pure standard modules, never a platform driver.
fn allowed(file: const u8[:], dep: const u8[:]) -> bool {
    if dep == "std" || dep == "dictionary" || dep == "math" || dep == "binary" { return true; }
    if file == "infrastructure/macos/geometry.k" || file == "infrastructure/macos/sdl.k" || file == "infrastructure/macos/accessibility.k" || file == "infrastructure/macos/file_drop.k" { return dep == "ffi"; }
    if file == "win32.k" { return dep == "application" || dep == "infrastructure.win32.abi" || dep == "infrastructure.win32.runtime" || dep == "infrastructure.win32.clipboard" || dep == "infrastructure.win32.geometry" || dep == "infrastructure.win32.visibility" || dep == "infrastructure.win32.menu"; }
    if file == "infrastructure/win32/runtime.k" || file == "infrastructure/win32/clipboard.k" || file == "infrastructure/win32/geometry.k" || file == "infrastructure/win32/visibility.k" || file == "infrastructure/win32/menu.k" { return dep == "ffi"; }
    if (file == "macos_ime.k" || file == "macos.k") && (dep == "infrastructure.macos.sdl_abi" || dep == "infrastructure.macos.sdl") { return true; }
    if file == "macos_ime.k" { return dep == "desktop" || dep == "infrastructure.macos.input_abi" || dep == "infrastructure.macos.input"; }
    if file == "infrastructure/macos/input.k" { return dep == "gfx" || dep == "ffi"; }
    if file == "macos.k" { return dep == "application" || dep == "infrastructure.macos.abi" || dep == "infrastructure.macos.runtime" || dep == "infrastructure.macos.pasteboard" || dep == "infrastructure.macos.menu" || dep == "infrastructure.macos.dock" || dep == "infrastructure.macos.accessibility" || dep == "infrastructure.macos.file_drop" || dep == "infrastructure.macos.visibility" || dep == "infrastructure.macos.geometry"; }
    if file == "infrastructure/macos/runtime.k" || file == "infrastructure/macos/pasteboard.k" || file == "infrastructure/macos/menu.k" || file == "infrastructure/macos/dock.k" { return dep == "ffi"; }
    if file == "macos_windows.k" { return dep == "windows" || dep == "macos" || dep == "infrastructure.macos.window_host" || dep == "macos_ime"; }
    if file == "windows.k" { return dep == "desktop" || dep == "infrastructure.windows" || dep == "infrastructure.window_wire" || dep == "infrastructure.window_menu" || dep == "infrastructure.window_input" || dep == "infrastructure.window_accessibility" || dep == "infrastructure.window_files" || dep == "infrastructure.window_geometry"; }
    if file == "infrastructure/window_input.k" || file == "infrastructure/macos/window_host.k" { return dep == "gfx"; }
    if file == "infrastructure/windows.k" { return dep == "os" || dep == "net" || dep == "gfx" || dep == "ui"; }
    if file == "desktop.k" { return dep == "application" || dep == "presentation" || dep == "infrastructure.desktop" || dep == "infrastructure.glyphs"; }
    if file == "browser.k" { return dep == "presentation" || dep == "application" || dep == "infrastructure.browser" || dep == "infrastructure.browser_accessibility" || dep == "infrastructure.browser_platform"; }
    if file == "background.k" { return dep == "application" || dep == "infrastructure.background" || dep == "infrastructure.image_loader"; }
    if file == "kgpui.k" { return dep == "application" || dep == "presentation" || dep == "infrastructure.mobile"; }
    if file == "infrastructure/desktop.k" || file == "infrastructure/glyphs.k" { return dep == "gfx" || dep == "ui" || dep == "vec"; }
    if file == "infrastructure/browser.k" || file == "infrastructure/browser_accessibility.k" || file == "infrastructure/browser_platform.k" { return dep == "base64"; }
    if file == "infrastructure/image_loader.k" { return dep == "channel" || dep == "os" || dep == "std"; }
    if file == "infrastructure/background.k" { return dep == "channel" || dep == "os"; }
    if file == "infrastructure/mobile.k" { return dep == "std"; }
    if file == "domain.k" { return starts(dep, "domain."); }
    if file == "application.k" { return dep == "domain" || starts(dep, "application."); }
    if file == "presentation.k" { return dep == "domain" || starts(dep, "presentation."); }
    for name in ["shared", "graphics", "state", "editing", "layout", "interaction", "accessibility", "typography"] {
        if file != str("domain/", name, ".k") { continue; }
        if starts(dep, str("domain.", name, ".")) { return true; }
        if name == "typography" { return dep == "domain.editing" || dep == "domain.graphics"; }
        if name == "layout" || name == "accessibility" { return dep == "domain.editing"; }
        if name == "interaction" { return dep == "domain.layout"; }
        return name != "shared" && dep == "domain.shared";
    }
    false
}
fn word(c: u8) -> bool {
    (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_' || c >= 128
}

// Scan declarations regardless of indentation or line breaks. K permits
// nested comments. Keep strings opaque so a path in a from clause fails.
fn sdl_declaration(src: const u8[:]) -> i64 {
    for signature in [
        "extern ptr fn window_flags(fp: u64, w: u64) -> u64;",
        "extern ptr fn window_pair(fp: u64, w: u64, x: u64, y: u64) -> u8;",
        "extern ptr fn configure_pair(fp: u64, w: u64, x: i32, y: i32) -> u8;",
        "extern ptr fn configure_flag(fp: u64, w: u64, on: u8) -> u8;",
        "extern ptr fn window_action(fp: u64, w: u64) -> u8;",
        "extern ptr fn window_display(fp: u64, w: u64) -> u32;",
        "extern ptr fn primary_display(fp: u64) -> u32;",
        "extern ptr fn display_bounds(fp: u64, id: u32, rect: u64) -> u8;",
        "extern ptr fn display_scale(fp: u64, id: u32) -> f32;",
        "extern ptr fn main_thread(fp: u64) -> u8;",
        "extern ptr fn windows_list(fp: u64, count: u64) -> u64;",
        "extern ptr fn free_list(fp: u64, list: u64);",
        "extern ptr fn properties(fp: u64, window: u64) -> u32;",
        "extern ptr fn property(fp: u64, id: u32, name: u64, fallback: u64) -> u64;",
    ] {
        if starts(src, signature) { return signature.len; }
    }
    0
}
fn input_declaration(src: const u8[:]) -> i64 {
    for signature in [
        "extern ptr fn push_event(fp: u64, event: u64) -> u8;",
        "extern ptr fn window_id(fp: u64, window: u64) -> u32;",
        "extern ptr fn watch(fp: u64, callback: u64, data: u64) -> u8;",
        "extern ptr fn unwatch(fp: u64, callback: u64, data: u64);",
        "extern ptr fn window_size(fp: u64, window: u64, width: u64, height: u64) -> u8;",
        "extern ptr fn set_area(fp: u64, window: u64, rect: u64, cursor: i32) -> u8;",
    ] {
        if starts(src, signature) { return signature.len; }
    }
    0
}
fn abi_declaration(src: const u8[:]) -> i64 {
    for signature in [
        "extern ptr fn pool_push(fp: u64) -> u64;",
        "extern ptr fn pool_pop(fp: u64, token: u64);",
        "extern ptr fn lookup(fp: u64, name: u64) -> u64;",
        "extern ptr fn send0(fp: u64, obj: u64, sel: u64) -> u64;",
        "extern ptr fn send1(fp: u64, obj: u64, sel: u64, a: u64) -> u64;",
        "extern ptr fn send2(fp: u64, obj: u64, sel: u64, a: u64, b: u64) -> u64;",
        "extern ptr fn notify0(fp: u64, obj: u64, sel: u64);",
        "extern ptr fn notify1(fp: u64, obj: u64, sel: u64, a: u64);",
        "extern ptr fn flag0(fp: u64, obj: u64, sel: u64) -> u8;",
        "extern ptr fn flag1(fp: u64, obj: u64, sel: u64, a: u64) -> u8;",
        "extern ptr fn flag2(fp: u64, obj: u64, sel: u64, a: u64, b: u64) -> u8;",
        "extern ptr fn allocate_class(fp: u64, parent: u64, name: u64, extra: u64) -> u64;",
        "extern ptr fn class_operation(fp: u64, type_id: u64);",
        "extern ptr fn add_method(fp: u64, type_id: u64, sel: u64, imp: u64, encoding: u64) -> u8;",
        "extern ptr fn flag3(fp: u64, obj: u64, sel: u64, a: u64, b: u64, c: u64) -> u8;",
        "extern ptr fn ax_rect(fp: u64, obj: u64, sel: u64) -> AXRect;",
        "extern ptr fn ax_set_rect(fp: u64, obj: u64, sel: u64, rect: AXRect);",
        "extern ptr fn ax_range(fp: u64, obj: u64, sel: u64) -> AXRange;",
        "extern ptr fn ax_set_range(fp: u64, obj: u64, sel: u64, range: AXRange);",
        "extern ptr fn ax_substring(fp: u64, obj: u64, sel: u64, range: AXRange) -> u64;",
        "extern ptr fn drag_location(fp: u64, obj: u64, sel: u64) -> NativePoint;",
        "extern ptr fn convert_location(fp: u64, obj: u64, sel: u64, point: NativePoint, view: u64) -> NativePoint;",
        "extern ptr fn drag_image(fp: u64, obj: u64, sel: u64, rect: AXRect, image: u64);",
        "extern ptr fn drag_begin(fp: u64, obj: u64, sel: u64, items: u64, event: u64, source: u64) -> u64;",
        "extern ptr fn window_location(fp: u64, obj: u64, sel: u64, point: NativePoint) -> NativePoint;",
        "extern ptr fn adopt_protocol(fp: u64, cls: u64, proto: u64) -> u8;",
        "extern ptr fn ax_double_value(fp: u64, obj: u64, sel: u64) -> f64;",
        "extern ptr fn ax_number(fp: u64, obj: u64, sel: u64, value: f64) -> u64;",
        "extern ptr fn ax_post(fp: u64, obj: u64, notification: u64);",
    ] {
        if starts(src, signature) { return signature.len; }
    }
    0
}
fn win32_declaration(src: const u8[:]) -> i64 {
    for signature in [
        "extern ptr fn win_u32_0(fp: u64) -> u32;",
        "extern ptr fn win_u32_1(fp: u64, a: u64) -> u32;",
        "extern ptr fn win_i32_0(fp: u64) -> i32;",
        "extern ptr fn win_i32_1(fp: u64, a: u64) -> i32;",
        "extern ptr fn win_i32_2(fp: u64, a: u64, b: u64) -> i32;",
        "extern ptr fn win_i32_4(fp: u64, a: u64, b: u64, c: u64, d: u64) -> i32;",
        "extern ptr fn win_i32_6(fp: u64, a: u64, b: u64, c: u64, d: u64, e: u64, f: u64) -> i32;",
        "extern ptr fn win_u64_0(fp: u64) -> u64;",
        "extern ptr fn win_u64_1(fp: u64, a: u64) -> u64;",
        "extern ptr fn win_u64_2(fp: u64, a: u64, b: u64) -> u64;",
    ] {
        if starts(src, signature) { return signature.len; }
    }
    0
}
fn violation(file: const u8[:], src: const u8[:]) -> i64 {
    var i = 0;
    var pending = -1;
    var dep: u8[>..] = [];
    while i < src.len {
        let c = src[i];
        if c <= 32 { i += 1; continue; }
        if starts(src[i..], "//") {
            while i < src.len && src[i] != 10 && src[i] != 13 { i += 1; }
            continue;
        }
        if starts(src[i..], "/*") {
            var depth = 1;
            i += 2;
            while depth > 0 && i < src.len {
                if starts(src[i..], "/*") { depth += 1; i += 2; }
                else if starts(src[i..], "*/") { depth -= 1; i += 2; }
                else { i += 1; }
            }
            if depth != 0 { return i; }
            continue;
        }
        let start = i;
        i += 1;
        if c == 34 || c == 39 {
            if pending >= 0 { return pending; }
            let width = if c == 34 && starts(src[start..], "\"\"\"") { 3 } else { 1 };
            i = start + width;
            while i < src.len && !starts(src[i..], src[start..start + width]) {
                if width == 1 && src[i] == 92 { i += 1; }
                i += 1;
            }
            if i >= src.len { return start; }
            i += width;
            continue;
        }
        if word(c) {
            while i < src.len && word(src[i]) { i += 1; }
        }
        let token = src[start..i];
        if token == "extern" {
            let input = file == "infrastructure/macos/input_abi.k";
            let sdl = file == "infrastructure/macos/sdl_abi.k";
            let win = file == "infrastructure/win32/abi.k";
            if (!input && !sdl && !win && file != "infrastructure/macos/abi.k") || pending >= 0 { return start; }
            let length = if sdl { sdl_declaration(src[start..]) } else if input { input_declaration(src[start..]) } else if win { win32_declaration(src[start..]) } else { abi_declaration(src[start..]) };
            if length == 0 { return start; }
            i = start + length;
            continue;
        }
        if pending >= 0 {
            if c == ';' {
                if dep.len == 0 || dep[dep.len - 1] == '.' || !allowed(file, dep) { return pending; }
                pending = -1;
                dep.clear();
            } else {
                let expect_name = dep.len == 0 || dep[dep.len - 1] == '.';
                if (expect_name && !word(c)) || (!expect_name && c != '.') { return pending; }
                dep.append(token);
            }
        } else if token == "import" { pending = start; }
    }
    pending
}
fn main() {
    let leaf = "domain/editing/editor.k";
    assert(violation(leaf, "import std; /* extern /* import gfx; */ */ // import os;") == -1);
    assert(violation(leaf, "let s = \"extern import gfx;\";") == -1);
    assert(violation("domain/editing.k", "import domain . editing . ime;") == -1);
    assert(violation(leaf, "  import\tgfx;") >= 0);
    assert(violation(leaf, "import std; import\nui;") >= 0);
    assert(violation(leaf, "  extern/*comment*/ fn x();") >= 0);
    assert(violation("domain.k", "import domain.shared from \"../KUI\";") >= 0);
    assert(violation("domain.k", "import domain.shared from kui;") >= 0);
    assert(violation("infrastructure/macos/abi.k", "extern fn bad();") >= 0);
    assert(violation("infrastructure/macos/abi.k", "extern ptr fn custom(fp: u64);") >= 0);
    assert(violation(leaf, "import ffi;") >= 0);
    assert(violation(leaf, "extern ptr fn pool_push(fp: u64) -> u64;") >= 0);
    assert(violation("infrastructure/macos/input_abi.k", "extern ptr fn pool_push(fp: u64) -> u64;") >= 0);
    assert(violation("infrastructure/macos/sdl_abi.k", "extern ptr fn ax_post(fp: u64, obj: u64, notification: u64);") >= 0);
    assert(violation("infrastructure/macos/abi.k", "extern ptr fn ax_number(fp: u64, obj: u64, sel: u64, value: f32) -> u64;") >= 0);
    assert(violation("presentation/accessibility.k", "extern ptr fn ax_number(fp: u64, obj: u64, sel: u64, value: f64) -> u64;") >= 0);
    assert(violation("infrastructure/macos/abi.k", "extern ptr fn ax_double_value(fp: u64, obj: u64, sel: u64) -> f32;") >= 0);
    let files = args();
    assert(files.len > 1);
    for i in 1..files.len {
        let file = files[i];
        var src: u8[>..] = [];
        assert(read_file(file, src));
        let offset = violation(file, src);
        if offset >= 0 {
            print(file, " forbidden declaration at byte ", offset, " ", src[offset..min(src.len, offset + 72)]);
            assert(false);
        }
    }
    print(files.len - 1, " library modules passed dependency checks");
}

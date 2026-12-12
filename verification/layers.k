import os;
import std;

fn starts(s: const u8[:], prefix: const u8[:]) -> bool {
    s.len >= prefix.len && s[..prefix.len] == prefix
}
// The module composition files own cross-context dependencies. Leaf files
// can use their context and pure standard modules, never a platform driver.
fn allowed(file: const u8[:], dep: const u8[:]) -> bool {
    if dep == "std" || dep == "dictionary" || dep == "math" || dep == "binary" { return true; }
    if file == "windows.k" { return dep == "desktop" || dep == "infrastructure.windows" || dep == "infrastructure.window_wire"; }
    if file == "infrastructure/windows.k" { return dep == "os" || dep == "net" || dep == "gfx" || dep == "ui"; }
    if file == "desktop.k" { return dep == "application" || dep == "presentation" || dep == "infrastructure.desktop" || dep == "infrastructure.glyphs"; }
    if file == "browser.k" { return dep == "presentation" || dep == "infrastructure.browser"; }
    if file == "background.k" { return dep == "application" || dep == "infrastructure.background"; }
    if file == "kgpui.k" { return dep == "application" || dep == "presentation"; }
    if file == "infrastructure/desktop.k" || file == "infrastructure/glyphs.k" { return dep == "gfx" || dep == "ui" || dep == "vec"; }
    if file == "infrastructure/browser.k" { return dep == "base64"; }
    if file == "infrastructure/background.k" { return dep == "channel"; }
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
        if token == "extern" { return start; }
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

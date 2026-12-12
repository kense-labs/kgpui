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
fn main() {
    let files = args();
    assert(files.len > 1);
    for i in 1..files.len {
        let file = files[i];
        var src: u8[>..] = [];
        assert(read_file(file, src));
        var start = 0;
        for j in src.len {
            if src[j] != 10 { continue; }
            let line = src[start..j];
            start = j + 1;
            if starts(line, "extern ") { print(file, " foreign declaration"); assert(false); }
            if !starts(line, "import ") { continue; }
            if line.len < 9 || line[line.len - 1] != ';' || !allowed(file, line[7..line.len - 1]) {
                print(file, " forbidden dependency ", line);
                assert(false);
            }
        }
    }
    print(files.len - 1, " library modules passed dependency checks");
}

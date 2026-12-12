namespace kgpui;
import std;

// The native text channel is NUL-terminated. Never acknowledge a cut if
// the platform would silently discard the suffix.
fn clipboard_text_valid(text: const u8[:]) -> bool {
    for b in text { if b == 0 { return false; } }
    valid_utf8(text)
}
fn copy_selection(e: Editor&, out: u8[>..]&) -> bool {
    let a = min(e.selection.anchor, e.selection.cursor);
    let b = max(e.selection.anchor, e.selection.cursor);
    if e.composing || a < 0 || b >= e.boundaries.len || a == b { return false; }
    let text = e.text[e.boundaries[a]..e.boundaries[b]];
    if !clipboard_text_valid(text) { return false; }
    out.clear();
    out.append(text);
    true
}
fn paste_text(e: Editor&, text: const u8[:], single_line: bool = false) -> bool {
    if e.composing || text.len == 0 || !clipboard_text_valid(text) { return false; }
    if !single_line { return e.insert_text(text); }
    var line: u8[>..] = [];
    for b in text { if b != 10 && b != 13 { line.push(b); } }
    line.len > 0 && e.insert_text(line)
}

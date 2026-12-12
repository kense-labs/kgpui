namespace kgpui;

enum ClipboardAction { Copy, Cut, Paste }
// The port exchanges owned bytes synchronously. Only an acknowledged write
// permits a destructive edit. A failed read must preserve the selection.
fn clipboard_action<F>(editor: Editor&, action: ClipboardAction, single_line: bool) -> bool {
    if editor.composing { return false; }
    var text: u8[>..] = [];
    match action {
        Paste => { return F(false, text) && editor.paste_text(text, single_line); },
        _ => {
            if !editor.copy_selection(text) || !F(true, text) { return false; }
            match action { Cut => { return editor.erase(true); }, _ => { return true; } }
        },
    }
}

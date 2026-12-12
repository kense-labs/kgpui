namespace macos_windows;
import gfx;

// A native menu belongs to the application in the child process. Only
// one-based item indices leave that process, never Objective-C handles.
fn serve(fonts: desktop::Fonts = desktop::Fonts { faces: [], .. }) -> bool {
    if !windows::is_child() { return false; }
    var accessibility = macos::AccessibilityHost { .. };
    var menus = macos::MenuHost { .. };
    var input = macos_ime::Input { .. };
    windows::run_child(fonts) { kind, bar, index, commands, batch =>
        if kind == windows::PUBLISH_AX {
            let size = gfx::screen_size();
            var draft = kgpui::Semantics { .. };
            windows::decode_accessibility(batch.ax_packet, batch.ax_version + 1, draft) &&
                accessibility.install(draft, kgpui::Rect { 0, 0, size.x, size.y })
        } else if kind == windows::REMOVE_AX {
            accessibility.close();
            true
        } else if kind == windows::POLL_AX {
            accessibility.take_requests(batch.ax_events, batch.ax_bytes);
            true
        } else if kind == windows::PERFORM_AX {
            var c = windows::Cursor { bytes: batch.ax_packet, .. };
            var text: u8[>..<] = [];
            let event = c.read_request(batch.ax_version, text);
            c.done() && accessibility.perform_accessible(event, text)
        } else if kind == windows::INPUT {
            if index == 1 { input.open_window_input() }
            else { input.close(); true }
        } else if kind == windows::POLL_INPUT {
            if input.window == 0 { batch.capture_plain() }
            else {
                let synced = input.collect(gfx::events());
                batch.capture_marks(input.events, input.marks, input.bytes, synced)
            }
        } else if kind == windows::INPUT_AREA {
            let size = gfx::screen_size();
            input.position_area(kgpui::Rect { 0, 0, size.x, size.y }, batch.caret)
        } else if kind == windows::INJECT_MARK {
            input.queue_mark(batch.synthetic, batch.cursor, batch.length)
        } else if kind == windows::INSTALL_MENU { menus.install(bar) }
        else if kind == windows::REMOVE_MENU { menus.close(); true }
        else if kind == windows::PERFORM_MENU { menus.perform(index) }
        else {
            let count = menus.drain(commands);
            menus.take_will_open()
        }
    }
    true
}

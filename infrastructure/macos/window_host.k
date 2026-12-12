namespace macos_windows;
import gfx;

// A native menu belongs to the application in the child process. Only
// one-based item indices leave that process, never Objective-C handles.
fn serve(fonts: desktop::Fonts = desktop::Fonts { faces: [], .. }) -> bool {
    if !windows::is_child() { return false; }
    var menus = macos::MenuHost { .. };
    var input = macos_ime::Input { .. };
    windows::run_child(fonts) { kind, bar, index, commands, batch =>
        if kind == windows::INPUT {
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

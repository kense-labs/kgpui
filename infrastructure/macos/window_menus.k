namespace macos_windows;

// A native menu belongs to the application in the child process. Only
// one-based item indices leave that process, never Objective-C handles.
fn serve(fonts: desktop::Fonts = desktop::Fonts { faces: [], .. }) -> bool {
    if !windows::is_child() { return false; }
    var menus = macos::MenuHost { .. };
    windows::run_child(fonts) { kind, bar, index, commands =>
        if kind == windows::INSTALL_MENU { menus.install(bar) }
        else if kind == windows::REMOVE_MENU { menus.close(); true }
        else if kind == windows::PERFORM_MENU { menus.perform(index) }
        else {
            let count = menus.drain(commands);
            menus.take_will_open()
        }
    }
    true
}

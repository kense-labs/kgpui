namespace macos;

// Apple 64-bit ABI. Only object, selector, pointer and integer arguments.
// Fixed arities matter on arm64. Geometry signatures follow below.
extern ptr fn pool_push(fp: u64) -> u64;
extern ptr fn pool_pop(fp: u64, token: u64);
extern ptr fn lookup(fp: u64, name: u64) -> u64;
extern ptr fn send0(fp: u64, obj: u64, sel: u64) -> u64;
extern ptr fn send1(fp: u64, obj: u64, sel: u64, a: u64) -> u64;
extern ptr fn send2(fp: u64, obj: u64, sel: u64, a: u64, b: u64) -> u64;
extern ptr fn notify0(fp: u64, obj: u64, sel: u64);
extern ptr fn notify1(fp: u64, obj: u64, sel: u64, a: u64);
extern ptr fn flag0(fp: u64, obj: u64, sel: u64) -> u8;
extern ptr fn flag1(fp: u64, obj: u64, sel: u64, a: u64) -> u8;
extern ptr fn flag2(fp: u64, obj: u64, sel: u64, a: u64, b: u64) -> u8;
extern ptr fn allocate_class(fp: u64, parent: u64, name: u64, extra: u64) -> u64;
extern ptr fn class_operation(fp: u64, type_id: u64);
extern ptr fn add_method(fp: u64, type_id: u64, sel: u64, imp: u64, encoding: u64) -> u8;
extern ptr fn flag3(fp: u64, obj: u64, sel: u64, a: u64, b: u64, c: u64) -> u8;

export raw "kgpui_menu_command" fn menu_command(target: u64, command: u64, sender: u64) {
    receive_command(target, command, sender);
}

export raw "kgpui_dock_menu" fn dock_callback(target: u64, command: u64, app: u64) -> u64 {
    if target != dock_proxy || dock_epoch == 0 { return 0; }
    dock_root
}
export raw "kgpui_dock_responds" fn dock_responds(target: u64, command: u64, requested: u64) -> u8 {
    if flag1(system.msg, dock_type, selector("instancesRespondToSelector:"), requested) != 0 { return 1; }
    if target != dock_proxy { return 0; }
    flag1(system.msg, prior_delegate, command, requested)
}
export raw "kgpui_dock_forward" fn dock_forward(target: u64, command: u64, requested: u64) -> u64 {
    if target != dock_proxy || flag1(system.msg, prior_delegate, selector("respondsToSelector:"), requested) == 0 { return 0; }
    prior_delegate
}

// AppKit geometry on Apple Silicon. NSRect is four CGFloat values.
struct AXRect { x: f64, y: f64, w: f64, h: f64 }
struct AXRange { location: u64, length: u64 }
extern ptr fn ax_rect(fp: u64, obj: u64, sel: u64) -> AXRect;
extern ptr fn ax_set_rect(fp: u64, obj: u64, sel: u64, rect: AXRect);
extern ptr fn ax_range(fp: u64, obj: u64, sel: u64) -> AXRange;
extern ptr fn ax_set_range(fp: u64, obj: u64, sel: u64, range: AXRange);
extern ptr fn ax_substring(fp: u64, obj: u64, sel: u64, range: AXRange) -> u64;
extern ptr fn ax_post(fp: u64, obj: u64, notification: u64);
export raw "kgpui_ax_press" fn ax_press(obj: u64, cmd: u64) -> u8 {
    if ax_enqueue(obj, kgpui::AccessibleAction.Press, 0, AXRange { .. }) { return 1; }
    0
}
export raw "kgpui_ax_focus" fn ax_focus(obj: u64, cmd: u64, focused: u8) {
    if focused != 0 { let queued = ax_enqueue(obj, kgpui::AccessibleAction.Focus, 0, AXRange { .. }); }
}
export raw "kgpui_ax_value" fn ax_value(obj: u64, cmd: u64, value: u64) {
    let queued = ax_enqueue(obj, kgpui::AccessibleAction.Value, value, AXRange { .. });
}
export raw "kgpui_ax_select" fn ax_select(obj: u64, cmd: u64, range: AXRange) {
    let queued = ax_enqueue(obj, kgpui::AccessibleAction.Select, 0, range);
}
export raw "kgpui_ax_allowed" fn ax_allowed(obj: u64, cmd: u64, requested: u64) -> u8 {
    if allow_accessibility(obj, cmd, requested) { return 1; }
    0
}

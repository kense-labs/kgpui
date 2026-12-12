namespace kgpui;

// Return one activation ID or zero. An inert top layer still blocks clicks.
fn dispatch(state: State&, targets: const Target[:], event: Input) -> i64 {
    if event.cancel { state = State { .. }; return 0; }
    var hit = 0;
    var hitFocus = 0;
    var current = -1;
    var captured = false;
    for i in targets.len {
        let t = targets[i];
        if t.focusable && t.id == state.focus { current = i; }
        if t.enabled && t.id == state.capture { captured = true; }
        if inside(t.bounds, event.x, event.y) {
            hit = if t.enabled { t.id } else { 0 };
            hitFocus = if t.focusable { t.id } else { 0 };
        }
    }
    state.hover = hit;
    if !captured { state.capture = 0; }
    if current < 0 { state.focus = 0; }
    if event.down {
        state.keyboard = false;
        state.capture = hit;
        state.focus = hitFocus;
    }
    if event.up {
        let pressed = state.capture;
        state.capture = 0;
        if pressed != 0 && pressed == hit { return hit; }
    }
    if event.tab && !event.down {
        state.keyboard = true;
        if current < 0 && event.reverse { current = 0; }
        for step in targets.len {
            current = (current + (if event.reverse { targets.len - 1 } else { 1 })) % targets.len;
            if targets[current].focusable {
                state.focus = targets[current].id;
                break;
            }
        }
    }
    if event.activate {
        state.keyboard = true;
        for t in targets {
            if t.id == state.focus && t.enabled { return t.id; }
        }
    }
    0
}

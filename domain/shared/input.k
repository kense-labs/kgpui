namespace kgpui;

// Positive, unique element IDs belong to the caller.
// Keep State across frames. Dispatch once per ordered input event.
struct Target { id: i64, bounds: Rect, focusable: bool, enabled: bool }
struct State { focus: i64, capture: i64, hover: i64, keyboard: bool }
struct Input {
    x:        f32, y: f32, down: bool, up: bool, tab: bool, reverse: bool,
    activate: bool, cancel: bool,
}

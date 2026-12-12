namespace kgpui;

// A platform surface owns one logical window. Closing a window invalidates
// outstanding handles before the slot can be reused by a new surface.
struct Window { root: i64, input: State, repaint: bool, minimized: bool, occluded: bool }
// Minimized and occluded are independent. An expose can arrive before the
// restore, and a restore may leave a window behind another one.
enum WindowChange { Minimize, Restore, Occlude, Expose }
fn drawable(w: Window) -> bool { !w.minimized && !w.occluded }
fn changed_visibility(previous: Window, change: WindowChange) -> Window {
    var w = previous;
    match change {
        Minimize => { w.minimized = true; },
        Restore => { w.minimized = false; },
        Occlude => { w.occluded = true; },
        Expose => { w.occluded = false; },
    }
    if !w.drawable() { w.input.capture = 0; w.input.hover = 0; }
    w.repaint = true;
    w
}

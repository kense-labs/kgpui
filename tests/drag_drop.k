import kgpui from "..";
import std;

fn main() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let vp = kgpui::Rect { 0, 0, 300, 120 };

    let built = ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex());
        // Source card: kind=1, payload=777, start_handler=10.
        let card = draft.child(root, kgpui::div(2).w(80).h(80).on_drag(1, 777, 10).on_drop(1, 20));
        // Compatible drop zone (kind=1): move_handler=30, drop_handler=31.
        let zone_ok = draft.child(root, kgpui::div(3).w(80).h(80).on_drop(1, 31).on_drag_move(1, 30).drag_over(kgpui::rgb(0x2563eb), 1));
        // Incompatible drop zone (kind=2): must not accept kind=1.
        let zone_other = draft.child(root, kgpui::div(4).w(80).h(80).on_drop(2, 41).drag_over(kgpui::rgb(0xdc2626), 2));
        // Deferred wildcard drop zone (kind=0) floating over x=120..160, y=40..80 (overlapping zone_ok!).
        let overlay_drop = draft.child(card, kgpui::div(5).deferred(2).anchored().anchor_position(120, 40).w(40).h(40).on_drop(0, 51));
        // Deferred non-drop blocker floating over x=80..110, y=50..80 (overlapping zone_ok!) must occlude drops.
        let blocker = draft.child(card, kgpui::div(6).deferred(3).anchored().anchor_position(80, 50).w(30).h(30));
    };
    assert(built);

    var drag = kgpui::DragSession { .. };

    // 1) Sub-threshold press + move + release does NOT start a drag.
    let e0 = drag.step_drag(tree, kgpui::WindowInput.Pointer { 20, 20, true, false }) { tid, s => tid != s.source_id };
    assert(drag.phase == kgpui::DragPhase.Armed && drag.source_id == 2);
    let e1 = drag.step_drag(tree, kgpui::WindowInput.Pointer { 22, 21, false, false }) { tid, s => tid != s.source_id };
    assert(drag.phase == kgpui::DragPhase.Armed);
    let e2 = drag.step_drag(tree, kgpui::WindowInput.Pointer { 22, 21, false, true }) { tid, s => tid != s.source_id };
    assert(drag.phase == kgpui::DragPhase.Idle);

    // 2) Drag past threshold -> Started -> Moved over zone_ok -> Dropped on zone_ok!
    let _ = drag.step_drag(tree, kgpui::WindowInput.Pointer { 20, 20, true, false }) { tid, s => tid != s.source_id };
    let started = drag.step_drag(tree, kgpui::WindowInput.Pointer { 30, 20, false, false }) { tid, s => tid != s.source_id };
    let is_started = match started { Started s => s.source_id == 2 && s.kind == 1 && s.payload == 777 && s.handler == 10, _ => false };
    assert(is_started && drag.phase == kgpui::DragPhase.Active);
    // Self-drop prevented by CanDrop (tid != s.source_id), so over_id == 0 over card.
    assert(drag.over_id == 0 && !drag.is_drag_over(tree, 2, 1));

    // Move onto zone_ok at (100, 20) (outside overlay_drop at y=40..80).
    let moved = drag.step_drag(tree, kgpui::WindowInput.Pointer { 100, 20, false, false }) { tid, s => tid != s.source_id };
    let is_moved = match moved { Moved m => m.target_id == 3 && m.handler == 30 && m.payload == 777, _ => false };
    assert(is_moved && drag.is_drag_over(tree, 3, 1) && !drag.is_drag_over(tree, 4, 2));

    // Move onto deferred wildcard overlay_drop at (130, 50) -> overlay beats zone_ok underneath!
    let moved_ov = drag.step_drag(tree, kgpui::WindowInput.Pointer { 130, 50, false, false }) { tid, s => tid != s.source_id };
    let is_ov = match moved_ov { Moved m => m.target_id == 5, _ => false };
    assert(is_ov && drag.is_drag_over(tree, 5, 0));

    // Move onto incompatible zone_other at (200, 20) -> rejected (target_id == 0).
    let moved_bad = drag.step_drag(tree, kgpui::WindowInput.Pointer { 200, 20, false, false }) { tid, s => tid != s.source_id };
    let is_bad = match moved_bad { Moved m => m.target_id == 0, _ => false };
    assert(is_bad && !drag.is_drag_over(tree, 4, 2));

    // Move onto deferred non-drop blocker at (95, 65) -> occluded, must NOT drop through to zone_ok!
    let blocked = drag.step_drag(tree, kgpui::WindowInput.Pointer { 95, 65, false, false }) { tid, s => tid != s.source_id };
    let is_blocked = match blocked { Moved m => m.target_id == 0, _ => false };
    assert(is_blocked && !drag.is_drag_over(tree, 3, 1));

    // New pointer down while active emits Cancelled instead of silently discarding it!
    let interrupted = drag.step_drag(tree, kgpui::WindowInput.Pointer { 20, 20, true, false }) { tid, s => tid != s.source_id };
    let was_interrupted = match interrupted { Cancelled c => c.source_id == 2 && c.payload == 777, _ => false };
    assert(was_interrupted && drag.phase == kgpui::DragPhase.Idle);

    // Re-arm and complete drop onto zone_ok cleanly!
    let _ = drag.step_drag(tree, kgpui::WindowInput.Pointer { 20, 20, true, false }) { tid, s => tid != s.source_id };
    let _ = drag.step_drag(tree, kgpui::WindowInput.Pointer { 100, 20, false, false }) { tid, s => tid != s.source_id };
    let dropped = drag.step_drag(tree, kgpui::WindowInput.Pointer { 100, 20, false, true }) { tid, s => tid != s.source_id };
    let is_dropped = match dropped { Dropped d => d.source_id == 2 && d.target_id == 3 && d.kind == 1 && d.payload == 777 && d.handler == 31, _ => false };
    assert(is_dropped && drag.phase == kgpui::DragPhase.Idle && drag.over_id == 0);

    // 3) Blur cancels active drag cleanly.
    let _ = drag.step_drag(tree, kgpui::WindowInput.Pointer { 20, 20, true, false }) { tid, s => true };
    let _ = drag.step_drag(tree, kgpui::WindowInput.Pointer { 100, 20, false, false }) { tid, s => true };
    assert(drag.phase == kgpui::DragPhase.Active);
    let blurred = drag.step_drag(tree, kgpui::WindowInput.Blur) { tid, s => true };
    let is_cancelled = match blurred { Cancelled c => c.source_id == 2 && c.payload == 777, _ => false };
    assert(is_cancelled && drag.phase == kgpui::DragPhase.Idle && drag.over_id == 0);

    // 4) Unmounting the dragged source reconciles and cancels active drag.
    let _ = drag.step_drag(tree, kgpui::WindowInput.Pointer { 20, 20, true, false }) { tid, s => true };
    let _ = drag.step_drag(tree, kgpui::WindowInput.Pointer { 100, 20, false, false }) { tid, s => true };
    assert(ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex());
        let zone = draft.child(root, kgpui::div(3).w(80).h(80).on_drop(1, 31));
    });
    let unmounted = drag.reconcile_drag(tree);
    let is_unmounted = match unmounted { Cancelled c => c.source_id == 2, _ => false };
    assert(is_unmounted && drag.phase == kgpui::DragPhase.Idle);

    // 5) Invalid drag/drop declarations reject frame and roll back cleanly.
    let before_nodes = tree.nodes.len;
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1));
        let bad = draft.child(root, kgpui::div(2).on_drag(0, 1, 1));
    });
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1));
        let bad = draft.child(root, kgpui::div(2).on_drop(1, 0));
    });
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1));
        let bad = draft.child(root, kgpui::div(2).drag_over(kgpui::rgb(0x112233), -1));
    });
    assert(tree.nodes.len == before_nodes);

    print("In-app drag threshold, kind filtering, can_drop, overlay precedence, blur/unmount cancel and rollback passed");
}

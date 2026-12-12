namespace kgpui;

// Apply native changes before routing the first event for a frame. The
// generation and root must both match the tree bound by the application.
fn surface_matches<G>(app: App<G>&, owner: Entity<Window>, tree: Tree&) -> bool {
    !app.stopped && valid(app.entries, owner) && tree.nodes.len > 0 && app.entries[owner.slot].value.root == tree.nodes[0].id
}
fn prepare_surface<G>(app: App<G>&, owner: Entity<Window>, tree: Tree&, viewport: Rect, resized: bool, gained: bool) -> bool {
    if !app.surface_matches(owner, tree) { return false; }
    if resized {
        let change = if viewport.w > 0 && viewport.h > 0 { WindowChange.Restore } else { WindowChange.Minimize };
        let visible = app.visibility(owner, change);
    }
    if gained { let activated = app.activate_window(owner); }
    if resized || app.entries[owner.slot].value.repaint { tree.layout(viewport); }
    true
}

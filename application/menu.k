namespace kgpui;

// Queue indices refer to the installed snapshot. Resolve against its
// original window generation so reused slots cannot receive stale actions.
struct MenuRoute {
    owner: Entity<Window>, generation: i64,
}
fn dispatch_menu<G>(app: App<G>&, route: MenuRoute, generation: i64, action: i64, actions: i64[>..<]&) -> bool {
    if generation <= 0 || route.generation != generation || action <= 0 || app.stopped ||
        !same_window(route.owner, app.active) || !app.drawable_window(route.owner) { return false; }
    if !app.request_frame(route.owner) { return false; }
    actions.push(action);
    true
}

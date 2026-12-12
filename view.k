namespace kgpui;

// A local entity can be detached, moved to another logical window and
// reattached. A prior attachment must never regain write access.
struct View<T> { model: Entity<T>, owner: Entity<Window>, revision: i64 }
fn attach<G, T>(app: App<G>&, store: Store<T>&, model: Entity<T>, window: Entity<Window>) -> View<T> {
    if !store.alive(model) || !valid(app.entries, window) { return View<T> { .. }; }
    let previous = store.entries[model.slot].owner;
    let old_dirty = app.request_frame(previous);
    let dirty = app.request_frame(window);
    store.entries[model.slot].owner = window;
    store.entries[model.slot].revision++;
    View<T> { model, window, store.entries[model.slot].revision }
}
fn attached<G, T>(app: App<G>&, store: Store<T>&, view: View<T>) -> bool {
    if !valid(app.entries, view.owner) || !store.alive(view.model) || view.revision == 0 { return false; }
    let entry = store.entries[view.model.slot];
    entry.revision == view.revision && entry.owner.slot == view.owner.slot &&
        entry.owner.generation == view.owner.generation
}
fn unmount<G, T>(app: App<G>&, store: Store<T>&, view: View<T>) -> bool {
    if !app.attached(store, view) { return false; }
    store.entries[view.model.slot].owner = Entity<Window> { .. };
    store.entries[view.model.slot].revision++;
    app.request_frame(view.owner)
}
fn publish<G, T, F>(app: App<G>&, store: Store<T>&, view: View<T>) -> bool {
    if !app.attached(store, view) { return false; }
    let before = store.entries[view.model.slot];
    var value = before.value;
    F(&value);
    if !app.attached(store, view) { return false; }
    let updated = store.commit_change(view.model, before.writes, value);
    updated && app.request_frame(view.owner)
}

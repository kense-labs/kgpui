import kgpui from "..";
struct Edit { digit: i64 }
struct Panel { value: i64 }
fn main() {
    var app = kgpui::App<bool> { .. };
    let a = app.open_window(1);
    let b = app.open_window(2);
    var editors = kgpui::Store<bool> { .. };
    var panels = kgpui::Store<Panel> { .. };
    let editor = editors.create(true);
    let other = editors.create(false);
    let left = panels.create(Panel { 0 });
    let right = panels.create(Panel { 0 });
    let x = app.attach(panels, left, a);
    let y = app.attach(panels, right, b);
    var events = kgpui::ViewEvents<bool, Panel, Edit> { .. };
    let first = events.subscribe_view(app, editors, editor, panels, x);
    let second = events.subscribe_view(app, editors, editor, panels, y);
    assert(first > 0 && second > first);
    assert(app.take_frame(a) && app.take_frame(b));
    assert(panels.observe(left, 42) > 0);
    var notified: i64[>..<] = [];
    assert(app.notify_view(panels, x) && app.notify_view(panels, x));
    panels.flush(notified);
    assert(notified == [42] && app.take_frame(a) && !app.take_frame(a) && !app.take_frame(b));
    assert(panels.entries[left.slot].writes == 0);
    assert(!events.emit_from(editors, other, Edit { 9 }));
    assert(events.emit_from(editors, editor, Edit { 1 }));
    assert(events.emit_from(editors, editor, Edit { 2 }));
    let n = events.deliver_views(app, editors, panels) { model, source, edit, token =>
        assert(source.slot == editor.slot && token == first);
        model.value = model.value * 10 + edit.digit;
        if edit.digit == 1 {
            assert(events.unsubscribe_view(second));
            assert(events.emit_from(editors, editor, Edit { 3 }));
        }
    };
    assert(n == 2 && panels.entries[left.slot].value.value == 12);
    assert(app.take_frame(a) && !app.take_frame(b));
    panels.flush(notified);
    assert(notified == [42]);
    let next = events.deliver_views(app, editors, panels) { model, source, edit, token =>
        model.value = model.value * 10 + edit.digit;
    };
    assert(next == 1 && panels.entries[left.slot].value.value == 123);
    assert(app.take_frame(a));
    assert(events.emit_from(editors, editor, Edit { 4 }));
    let conflict = events.deliver_views(app, editors, panels) { model, source, edit, token =>
        model.value = 888;
        let nested = events.deliver_views(app, editors, panels) { v, s, e, t => assert(false); };
        assert(nested == 0);
        let updated = panels.change(left) { p => p.value = 456; };
        assert(updated);
    };
    assert(conflict == 0 && panels.entries[left.slot].value.value == 456 && !app.take_frame(a));
    assert(events.emit_from(editors, editor, Edit { 5 }));
    let moved = app.attach(panels, left, b);
    assert(!app.notify_view(panels, x) && events.subscribe_view(app, editors, editor, panels, x) == 0);
    assert(app.take_frame(a) && app.take_frame(b));
    let discarded = events.deliver_views(app, editors, panels) { model, source, edit, token => assert(false); };
    assert(discarded == 0 && events.tokens.len == 0 && !app.take_frame(a) && !app.take_frame(b));
    let third = events.subscribe_view(app, editors, editor, panels, moved);
    assert(third > second && events.emit_from(editors, editor, Edit { 6 }));
    assert(app.close_window(b));
    let reused = app.open_window(3);
    assert(reused.slot == b.slot && app.take_frame(reused));
    let gone = events.deliver_views(app, editors, panels) { model, source, edit, token => assert(false); };
    assert(gone == 0 && events.tokens.len == 0 && !app.take_frame(reused));
    for kind in 8 { invalidate_during_callback(kind); }
    shared_store();
    fanout();
    print("View notification, delivery, reentrancy, migration, release and conflicting writes passed");
}
fn invalidate_during_callback(kind: i64) {
    var app = kgpui::App<bool> { .. };
    let window = app.open_window(1);
    var sources = kgpui::Store<bool> { .. };
    var targets = kgpui::Store<i64> { .. };
    let source = sources.create(true);
    let target = targets.create(42);
    let view = app.attach(targets, target, window);
    var events = kgpui::ViewEvents<bool, i64, i64> { .. };
    let token = events.subscribe_view(app, sources, source, targets, view);
    assert(token > 0 && app.take_frame(window));
    assert(events.emit_from(sources, source, 1) && events.emit_from(sources, source, 2));
    var calls = 0;
    let n = events.deliver_views(app, sources, targets) { value, sender, event, id =>
        calls++;
        value = 99;
        if kind == 0 {
            assert(sources.destroy(source));
            let reused = sources.create(true);
            assert(reused.slot == source.slot && !events.emit_from(sources, reused, 1));
        } else if kind == 1 {
            assert(targets.destroy(target));
            let reused = targets.create(42);
            assert(reused.slot == target.slot);
            let next = app.attach(targets, reused, window);
            assert(next.revision == view.revision && app.take_frame(window));
        } else if kind == 2 {
            assert(app.unmount(targets, view) && app.take_frame(window));
        } else if kind == 3 {
            let next = app.attach(targets, target, window);
            assert(next.revision > view.revision && app.take_frame(window));
        } else if kind == 4 {
            assert(app.close_window(window));
            let next = app.open_window(2);
            assert(app.take_frame(next));
        } else if kind == 5 {
            app.shutdown();
        } else if kind == 6 {
            assert(events.unsubscribe_view(token));
        } else {
            for i in 1024 { assert(events.subscribe_view(app, sources, source, targets, view) > token); }
            assert(events.unsubscribe_view(token));
        }
    };
    assert(n == 0 && calls == 1 && !app.take_frame(window));
    assert(targets.entries[target.slot].value == 42 && targets.entries[target.slot].writes == 0);
    assert(events.tokens.len == (if kind == 7 { 1024 } else { 0 }));
    assert(!events.unsubscribe_view(token));
}
fn shared_store() {
    var app = kgpui::App<bool> { .. };
    let window = app.open_window(1);
    var models = kgpui::Store<i64> { .. };
    let source = models.create(17);
    let target = models.create(0);
    let view = app.attach(models, target, window);
    var events = kgpui::ViewEvents<i64, i64, i64> { .. };
    let token = events.subscribe_view(app, models, source, models, view);
    assert(token > 0 && app.take_frame(window));
    assert(events.emit_from(models, source, 25));
    let n = events.deliver_views(app, models, models) { value, sender, event, id =>
        value = models.entries[sender.slot].value + event;
    };
    assert(n == 1 && models.entries[target.slot].value == 42 && app.take_frame(window));
}

// Every subset of twelve interleaved subscriptions, including publisher
// release and slot reuse before dispatch.
fn fanout() {
    for mask in 4096 {
        var app = kgpui::App<bool> { .. };
        let window = app.open_window(1);
        var models = kgpui::Store<i64> { .. };
        let a = models.create(0);
        let b = models.create(1);
        let target = models.create(2);
        let view = app.attach(models, target, window);
        var events = kgpui::ViewEvents<i64, i64, i64> { .. };
        for i in 12 {
            let source = if i % 2 == 0 { a } else { b };
            assert(events.subscribe_view(app, models, source, models, view) == i + 1);
        }
        assert(events.emit_from(models, b, 1));
        for i in 12 {
            if (mask >> i) & 1 == 1 { assert(events.unsubscribe_view(i + 1)); }
        }
        let emitted = events.emit_from(models, a, 2);
        let again = events.emit_from(models, b, 3);
        assert(emitted == ((mask & 1365) != 1365));
        assert(again == ((mask & 2730) != 2730));
        assert(models.destroy(a));
        let c = models.create(0);
        assert(!events.emit_from(models, c, 4));
        assert(events.subscribe_view(app, models, c, models, view) == 13);
        assert(events.emit_from(models, c, 5));
        var trace: i64[>..<] = [];
        let n = events.deliver_views(app, models, models) { value, source, event, token =>
            assert(source.generation == (if token == 13 { 2 } else { 1 }));
            trace.push(event * 100 + token);
            value++;
        };
        var expected: i64[>..<] = [];
        for j in 2 {
            for i in 6 {
                let token = 2 * i + 2;
                if (mask >> (token - 1)) & 1 == 0 { expected.push((1 + 2 * j) * 100 + token); }
            }
        }
        expected.push(513);
        assert(trace == expected && n == expected.len && models.entries[target.slot].value == n + 2);
        assert(events.tokens.len == (n + 1) / 2);
        assert(events.emit_from(models, c, 6) && events.queue.len == 1 && events.queue[0].token == 13);
    }
    print("4096 interleaved publisher and subscription subsets passed");
}

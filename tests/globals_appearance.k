import kgpui from "..";
import std;

struct Theme { dark: bool, accent: u32 }

fn main() {
    var app = kgpui::App<i64> { .. };
    let w1 = app.open_window(1);
    let w2 = app.open_window(2);
    assert(app.take_frame(w1) && app.take_frame(w2));

    // 1) WindowAppearance lifecycle: idempotent writes skip repaints, changes mark dirty.
    assert(app.window_appearance(w1) == kgpui::WindowAppearance.Light && !kgpui::is_dark(app.window_appearance(w1)));
    assert(!app.set_window_appearance(w1, kgpui::WindowAppearance.Light));
    assert(!app.take_frame(w1));
    assert(app.set_window_appearance(w1, kgpui::WindowAppearance.VibrantDark));
    assert(kgpui::is_dark(app.window_appearance(w1)) && app.take_frame(w1) && !app.take_frame(w2));

    // 2) Reactive GlobalCell<Theme>: coalesced updates, observer unsub, closed window pruning, reentrancy guard.
    var theme = kgpui::GlobalCell<Theme> { value: Theme { false, 0x2563eb }, .. };
    let t1 = theme.observe_global(app, w1, 10);
    let t2 = theme.observe_global(app, w2, 20);
    let t3 = theme.observe_global(app, w1, 30);
    assert(t1 > 0 && t2 > t1 && t3 > t2);

    // No-op update does not bump revision or notify.
    assert(!theme.update_global(app) { v => false });
    assert(theme.revision == 0 && !app.take_frame(w1));

    // Two consecutive updates coalesce into ONE notification per live observer.
    assert(theme.update_global(app) { v => v.dark = true; true });
    assert(theme.update_global(app) { v => v.accent = 0x16a34a; true });
    assert(theme.revision == 2 && app.take_frame(w1) && app.take_frame(w2));

    var seen_tags: i64[>..<] = [];
    var reentrant_count = 0;
    let count = theme.deliver_global(app) { owner, tag, val, rev, token =>
        assert(val.dark && val.accent == 0x16a34a && rev == 2);
        seen_tags.push(tag);
        // Unsubscribe t3 mid-batch: must NOT be delivered!
        if token == t1 { assert(theme.unobserve_global(t3)); }
        // Reentrant deliver_global must be ignored cleanly.
        reentrant_count += theme.deliver_global(app) { o, tg, vl, rv, tk => };
    };
    assert(count == 2 && reentrant_count == 0 && seen_tags == [10, 20]);

    // Closing w2 prunes its observer before next delivery (both during update_global and deliver_global).
    assert(app.close_window(w2));
    assert(theme.update_global(app) { v => v.accent = 0x9333ea; true });
    let w3 = app.open_window(3);
    let t4 = theme.observe_global(app, w3, 40);
    assert(t4 > 0 && theme.update_global(app) { v => v.accent = 0x9333eb; true });
    assert(app.close_window(w3));
    seen_tags.clear();
    let count2 = theme.deliver_global(app) { owner, tag, val, rev, token =>
        assert(owner == w1 && val.accent == 0x9333eb);
        seen_tags.push(tag);
    };
    assert(count2 == 1 && seen_tags == [10] && theme.observers.len == 1);

    // 3) FocusHandle.blur & clear_focus.
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    let btn = tree.add(root, 2, kgpui::Style { basis: 40, cross: 20, .. });
    tree.interact(btn, true, true);
    tree.layout(kgpui::Rect { 0, 0, 100, 100 });
    var st = kgpui::State { .. };
    let fh = kgpui::focus_handle(2);
    assert(fh.focus(tree, st) && fh.is_focused(st));
    assert(!kgpui::focus_handle(99).blur(st) && fh.is_focused(st));
    assert(fh.blur(st) && !fh.is_focused(st) && !fh.blur(st));
    assert(fh.focus(tree, st) && kgpui::clear_focus(st) && !kgpui::clear_focus(st));

    // 4) Transient observe/unobserve cycles auto-compact without deliver_global.
    for i in 64 {
        let tok = theme.observe_global(app, w1, 500 + i);
        assert(tok > 0 && theme.unobserve_global(tok));
    }
    assert(theme.observers.len < 32 && theme.live_count == 1);

    print("Reactive globals, coalesced observers, window appearance, pruning and focus blur passed");
}

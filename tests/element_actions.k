import kgpui from "..";
import std;

fn main() {
    var app = kgpui::App<i64> { .. };
    let win = app.open_window(1);
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let vp = kgpui::Rect { 0, 0, 300, 200 };

    let built = ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1, kgpui::Style { flow: kgpui::Flow.Stack, .. }));
        assert(draft.key_context(root, "Workspace"));
        assert(draft.capture_action(root, 100, 1001));
        assert(draft.on_action(root, 100, 1002));
        assert(draft.on_action(root, 200, 2001));

        let body = draft.child(root, kgpui::div(2).flex().w(300).h(200));
        let editor = draft.child(body, kgpui::div(3).w(150).h(200).track_focus().on_action(100, 1003));
        assert(draft.key_context(editor, "Editor mode=normal"));
        assert(draft.capture_action(editor, 100, 1004));

        let sidebar = draft.child(body, kgpui::div(4).w(150).h(200).track_focus().on_action(100, 1005));
        assert(draft.key_context(sidebar, "Sidebar"));

        var disabled_box = kgpui::div(5).w(50).h(50).track_focus().on_action(100, 1006);
        disabled_box.disabled = true;
        let _ = draft.child(editor, disabled_box);

        var modal_el = kgpui::div(6).w(200).h(120).on_action(100, 1007);
        modal_el.hidden = true;
        let modal = draft.child(root, modal_el);
        assert(draft.key_context(modal, "Modal"));
        let modal_input = draft.child(modal, kgpui::div(7).w(100).h(40).track_focus().on_action(100, 1008));
    };
    assert(built);

    // Build keymap with context predicates and a 2-stroke chord ("g g" -> action 100 in Editor).
    var map = kgpui::Keymap { .. };
    assert(map.bind_keys([kgpui::Key { 71, 0 }, kgpui::Key { 71, 0 }], 100, "Workspace > Editor && mode == normal"));
    assert(map.bind_keys([kgpui::Key { 83, 1 }], 200, "Workspace"));
    assert(map.bind_keys([kgpui::Key { 88, 0 }], 300, "Sidebar"));

    var contexts = kgpui::KeyContexts { .. };
    var router = kgpui::KeyRouter { .. };
    var actions: i64[>..<]        = [];
    var replay:  kgpui::Key[>..<] = [];
    var batch = kgpui::begin_input(state, kgpui::Point { -1, -1 }, actions);

    // Focus editor: build_key_contexts derives ["Workspace", "Editor mode=normal"].
    assert(kgpui::focus_handle(3).focus(tree, state));
    assert(tree.build_key_contexts(state.focus, contexts));
    let v1 = contexts.version;
    assert(contexts.layers.len == 2);
    // Rebuilding with unchanged focus must NOT bump version (preserves pending chords!).
    assert(tree.build_key_contexts(state.focus, contexts));
    assert(contexts.version == v1);

    // First 'g' arms chord; second 'g' dispatches action 100 along [root(capture 1001), editor(capture 1004), editor(bubble 1003), root(bubble 1002)].
    var trace: i64[>..<] = [];
    let g1 = batch.route_element_actions(tree, state, kgpui::WindowInput.Key { 71, 0, true, false, false, false, false }, [], actions, app, win, router, map, contexts, replay, 10, 999) { sig =>
        match sig {
            Action a => { trace.push(a.handler); kgpui::EventReply { .. } },
            _ => kgpui::EventReply { .. },
        }
    };
    assert(g1 && router.prefix.len == 1 && trace.len == 0 && contexts.version == v1);

    let g2 = batch.route_element_actions(tree, state, kgpui::WindowInput.Key { 71, 0, true, false, false, false, false }, [], actions, app, win, router, map, contexts, replay, 20, 999) { sig =>
        match sig {
            Action a => {
                assert(a.action == 100);
                trace.push(a.handler);
                kgpui::EventReply { redraw: true, .. }
            },
            _ => kgpui::EventReply { .. },
        }
    };
    assert(g2 && router.prefix.len == 0 && actions.len == 0);
    assert(trace == [1001, 1004, 1003, 1002]);

    // Stop propagation inside editor's bubble handler prevents root bubble (1002).
    trace.clear();
    let res = tree.dispatch_focus_action(state, 100) { handler, owner, phase =>
        trace.push(handler);
        kgpui::EventReply { stop: handler == 1003, redraw: handler == 1003, .. }
    };
    assert(res.handled && res.stopped && res.redraw && res.invoked == 3);
    assert(trace == [1001, 1004, 1003]);

    // Unhandled action 300 in Sidebar stays in actions queue for host fallback.
    assert(kgpui::focus_handle(4).focus(tree, state));
    assert(tree.build_key_contexts(state.focus, contexts) && contexts.version > v1);
    trace.clear();
    let x_hit = batch.route_element_actions(tree, state, kgpui::WindowInput.Key { 88, 0, true, false, false, false, false }, [], actions, app, win, router, map, contexts, replay, 30, 999) { sig =>
        match sig {
            Action a => { trace.push(a.handler); kgpui::EventReply { .. } },
            _ => kgpui::EventReply { .. },
        }
    };
    assert(x_hit && trace.len == 0 && actions.len == 1 && actions[0] == 300);
    actions.clear();

    // Modal scope isolates BOTH key contexts and action dispatch from Workspace root.
    let modal_idx = tree.ids.get(6);
    guard modal_idx else { assert(false); return; }
    assert(tree.open_scope(state, modal_idx));
    assert(state.focus == 7);
    assert(tree.build_key_contexts(state.focus, contexts));
    assert(contexts.layers.len == 1);
    trace.clear();
    let modal_res = tree.dispatch_focus_action(state, 100) { handler, owner, phase =>
        trace.push(handler);
        kgpui::EventReply { .. }
    };
    assert(modal_res.handled && trace == [1008, 1007]);
    assert(tree.close_scope(state));

    // Whitespace-padded context strings normalize identically and preserve contexts.version.
    var ws_tree = kgpui::Tree { .. };
    var ws_ui = kgpui::Elements { .. };
    var ws_ctx = kgpui::KeyContexts { .. };
    assert(ws_ui.render_elements(ws_tree, state, vp) { draft =>
        let r = draft.child(-1, kgpui::div(1).track_focus());
        assert(draft.key_context(r, ""));
        assert(draft.key_context(r, "  Editor   mode=normal  "));
    });
    assert(ws_tree.build_key_contexts(1, ws_ctx));
    let v_ws = ws_ctx.version;
    assert(ws_tree.build_key_contexts(1, ws_ctx) && ws_ctx.version == v_ws);

    // Invalid key context syntax or invalid action ID rejects frame and rolls back cleanly.
    let prior_listeners = tree.action_listeners.len;
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1));
        let bad = draft.key_context(root, "Bad=!");
    });
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).on_action(0, 10));
    });
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).capture_action(10, -1));
    });
    assert(tree.action_listeners.len == prior_listeners && ui.action_listeners.len == prior_listeners);

    print("Declarative key contexts, multi-stroke stability, capture/bubble action dispatch, scope isolation and rollback passed");
}

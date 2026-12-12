import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Routed events", 120, 100, true));
    defer host.close(images);
    editing();
    var tree = kgpui::Tree { .. };
    var elements = kgpui::Elements { .. };
    var scene = kgpui::Scene { .. };
    let mounted = host.render_view(tree, elements) { draft =>
        let root = draft.child(-1, kgpui::div(1).bg(kgpui::white()).hover(kgpui::rgb(0x991111)).focus_within(kgpui::rgb(0x116622)));
        let first = draft.child(root, kgpui::div(2, kgpui::Style { basis: 40, .. }).on_click(7), "One");
        let second = draft.child(root, kgpui::div(3, kgpui::Style { basis: 40, .. }).track_focus(), "Two");
    };
    assert(mounted);
    var clicks = 0;
    var tabs = 0;
    var entered = 0;
    var released = 0;
    for frame in 5 {
        let open = host.begin_event_frame(tree) { e =>
            var reply = kgpui::EventReply { .. };
            if e.kind == kgpui::EventKind.Enter && e.current == 1 { entered++; }
            if e.kind == kgpui::EventKind.Click && e.phase == kgpui::Phase.Bubble && e.current == 2 {
                clicks++;
                reply.action = 71; reply.prevent = true;
            }
            if e.kind == kgpui::EventKind.KeyDown && e.current == 1 && e.phase == kgpui::Phase.Capture && e.code == gfx::scancode("Tab") {
                tabs++;
                reply.prevent = tabs == 1;
            }
            if e.kind == kgpui::EventKind.KeyUp && e.current == 1 && e.phase == kgpui::Phase.Bubble { released++; }
            reply
        };
        assert(open && elements.paint_elements(tree, host.state, scene));
        assert(host.finish_frame(scene, images));
        let pixels = gfx::read_pixels(gfx::screen());
        let i = 4 * (95 * 120 + 10);
        if frame == 0 {
            gfx::inject_mouse(20, 20, gfx::MOUSE_LEFT, true);
            gfx::inject_mouse(20, 20, gfx::MOUSE_LEFT, false);
        } else if frame == 1 {
            assert(clicks == 1 && entered == 1 && host.actions.len == 1 && host.actions[0] == 71 && pixels[i] == 153);
            gfx::inject_key("Tab", true); gfx::inject_key("Tab", false);
        } else if frame == 2 {
            assert(tabs == 1 && released == 1 && host.state.focus == 2 && host.actions.len == 0);
            gfx::inject_key("Tab", true); gfx::inject_key("Tab", false);
        } else if frame == 3 {
            assert(tabs == 2 && released == 2 && host.state.focus == 3);
            gfx::inject_mouse(130, 120, gfx::MOUSE_LEFT, false);
        } else { assert(pixels[i + 1] == 102 && host.state.hover == 0 && entered == 1); }
    }
    print("Desktop routed events and nested hover/focus colors passed");
}

fn editing() {
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { clip: true, scroll: true, .. });
    let leaf = tree.add(root, 2, kgpui::Style { basis: 200, .. });
    tree.interact(leaf, true, true);
    tree.layout(kgpui::Rect { 0, 0, 120, 80 });
    var state = kgpui::State { focus: 2, .. };
    var pointer = desktop::Pointer { 3, 3 };
    var actions: i64[>..<]                = [];
    var routes:  desktop::EditRoute[>..<] = [];
    let events = [
        gfx::Event { kind: gfx::EVENT_MOUSE_BUTTON, down: true, button: gfx::MOUSE_RIGHT, x: 4, y: 10, .. },
        gfx::Event { kind: gfx::EVENT_MOUSE_BUTTON, down: false, button: gfx::MOUSE_RIGHT, x: 4, y: 10, .. },
        gfx::Event { kind: gfx::EVENT_MOUSE_WHEEL, y: -1, .. },
        gfx::Event { kind: gfx::EVENT_KEY, scancode: gfx::scancode("Left") as i32, down: true, .. },
        gfx::Event { kind: gfx::EVENT_KEY, scancode: gfx::scancode("Right") as i32, down: true, .. },
    ];
    var seen = 0;
    let changed = desktop::route_listeners(tree, state, pointer, actions, [], events, true, routes) { e =>
        if e.button == kgpui::PointerButton.Secondary { seen++; }
        let deny = e.kind == kgpui::EventKind.Scroll || e.code == gfx::scancode("Left");
        kgpui::EventReply { prevent: deny, redraw: deny, .. }
    };
    assert(changed && seen == 8 && actions.len == 0 && state.focus == 2 && state.capture == 0);
    assert(tree.nodes[0].offset == 0 && routes[3].target == 0 && routes[3].keyboard_action && routes[4].target == 2);
    let scrolled = desktop::route_listeners(tree, state, pointer, actions, [], events[2..3], true, routes) { e => kgpui::EventReply { .. } };
    assert(scrolled && tree.nodes[0].offset == 32);
    pointer.x = 130;
    var leaves = 0;
    let refreshed = desktop::route_listeners(tree, state, pointer, actions, [], [], true, routes) { e =>
        if e.kind == kgpui::EventKind.Leave { leaves++; }
        kgpui::EventReply { .. }
    };
    assert(refreshed && leaves == 2 && state.hover == 0);
}

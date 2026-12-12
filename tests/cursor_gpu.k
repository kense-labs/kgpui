import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;

fn main() {
    var host = desktop::Host { .. };
    assert(host.open("Cursor", 150, 100, true));
    var images = desktop::Images { .. };
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    tree.interact(root, true, true);
    var scene = kgpui::Scene { .. };
    var keys: kgpui::Binding[>..<] = [];
    let styles = [kgpui::CursorStyle.Arrow, kgpui::CursorStyle.IBeam, kgpui::CursorStyle.Crosshair, kgpui::CursorStyle.ClosedHand, kgpui::CursorStyle.OpenHand, kgpui::CursorStyle.PointingHand, kgpui::CursorStyle.ResizeLeft, kgpui::CursorStyle.ResizeRight, kgpui::CursorStyle.ResizeLeftRight, kgpui::CursorStyle.ResizeUp, kgpui::CursorStyle.ResizeDown, kgpui::CursorStyle.ResizeUpDown, kgpui::CursorStyle.ResizeUpLeftDownRight, kgpui::CursorStyle.ResizeUpRightDownLeft, kgpui::CursorStyle.ResizeColumn, kgpui::CursorStyle.ResizeRow, kgpui::CursorStyle.IBeamCursorForVerticalLayout, kgpui::CursorStyle.OperationNotAllowed, kgpui::CursorStyle.DragLink, kgpui::CursorStyle.DragCopy, kgpui::CursorStyle.ContextualMenu, kgpui::CursorStyle.Wait, kgpui::CursorStyle.Progress, kgpui::CursorStyle.Move, kgpui::CursorStyle.Inherit];
    gfx::inject_mouse(34, 35, 0, false);
    for style in styles {
        tree.nodes[root].cursor_style = style;
        assert(host.begin_frame(tree, keys));
        assert(host.cursor.applied == desktop::system_cursor(style) && host.is_cursor_visible());
        assert(host.finish_frame(scene, images));
    }
    gfx::text_input(true);
    host.cursor.policy.mode = kgpui::CursorHideMode.OnTyping;
    assert(gfx::inject_text("字"));
    gfx::inject_mouse(12, 12, 0, false);
    assert(host.begin_frame(tree, keys) && host.is_cursor_visible());
    assert(host.finish_frame(scene, images));
    gfx::inject_mouse(30, 30, 0, false);
    assert(gfx::inject_text("a"));
    assert(host.begin_frame(tree, keys) && !host.is_cursor_visible());
    assert(host.finish_frame(scene, images));
    assert(gfx::inject_focus(false));
    assert(host.begin_frame(tree, keys) && host.is_cursor_visible() && !host.hide_cursor_until_mouse_moves());
    assert(host.finish_frame(scene, images));
    let events = [
        gfx::Event { kind: gfx::EVENT_FOCUS_LOST, .. },
        gfx::Event { kind: gfx::EVENT_FOCUS_GAINED, .. },
        gfx::Event { kind: gfx::EVENT_TEXT, .. },
    ];
    var routes: desktop::EditRoute[>..<] = [];
    host.cursor.applied = gfx::CURSOR_DEFAULT;
    host.cursor.hidden = true;
    let shape = host.cursor.cursor_frame(tree, host.pointer, events, routes, true);
    assert(shape == gfx::CURSOR_DEFAULT && host.cursor.applied == -1 && host.cursor.policy.hidden);
    print("Headless cursor mapping, typing, motion and focus restoration passed");
}

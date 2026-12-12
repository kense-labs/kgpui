import kgpui from "..";
import std;

fn main() {
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { flow: kgpui::Flow.Stack, .. });
    let lower = tree.add(root, 2, kgpui::Style { .. });
    let upper = tree.add(root, 3, kgpui::Style { .. });
    tree.interact(lower, true, true);
    tree.interact(upper, false, false);
    tree.nodes[root].cursor_style = kgpui::CursorStyle.OpenHand;
    tree.nodes[lower].cursor_style = kgpui::CursorStyle.IBeam;
    tree.layout(kgpui::Rect { 0, 0, 100, 100 });
    assert(kgpui::css_cursor(tree.cursor_at(9, 9)) == "grab");
    tree.nodes[upper].cursor_style = kgpui::CursorStyle.OperationNotAllowed;
    assert(kgpui::css_cursor(tree.cursor_at(9, 9)) == "not-allowed");
    tree.targets[1].bounds.w = 10;
    assert(kgpui::css_cursor(tree.cursor_at(10, 9)) == "text");
    assert(kgpui::css_cursor(tree.cursor_at(100, 9)) == "default");
    tree.window_cursor = kgpui::CursorStyle.DragLink;
    assert(kgpui::css_cursor(tree.cursor_at(10, 9)) == "alias");
    let modes = [kgpui::CursorHideMode.Never, kgpui::CursorHideMode.OnTyping, kgpui::CursorHideMode.OnTypingAndAction];
    let signals = [kgpui::CursorSignal.Motion, kgpui::CursorSignal.Blur, kgpui::CursorSignal.Typing, kgpui::CursorSignal.KeyboardAction];
    for m in modes.len {
        for sequence in 4096 {
            var policy = kgpui::CursorPolicy { mode: modes[m], .. };
            var code = sequence;
            var last_hide = -1;
            var last_show = -1;
            for i in 6 {
                let event = code % 4;
                code /= 4;
                policy.observe_cursor(signals[event]);
                if event < 2 { last_show = i; }
                if (event == 2 && m > 0) || (event == 3 && m == 2) { last_hide = i; }
                assert(policy.hidden == (last_hide > last_show));
            }
        }
    }
    print("Cursor occlusion, inheritance and 12288 input sequences passed");
}

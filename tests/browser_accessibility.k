import kgpui from "..";
import kgpui.browser;
import std;
import os;
fn main() {
    var host = browser::Accessibility { window: 7, .. };
    var s = kgpui::Semantics { .. };
    var state = kgpui::State { focus: 2, .. };
    var actions: i64[>..<] = [];
    var editor = kgpui::Editor { .. };
    assert(editor.load_text("\nA😀</textarea>") && editor.select_range(2, 3));
    let view = kgpui::Rect { 0, 0, 320, 240 };
    s.begin_semantics(2);
    assert(s.add_semantic(kgpui::SemanticNode { id: 1, parent: -1, role: kgpui::Role.Window, bounds: view, enabled: true, .. }, "Test") == 0);
    assert(s.add_semantic(kgpui::SemanticNode { id: 2, parent: 0, role: kgpui::Role.ListBox, bounds: kgpui::Rect { 10, 5, 100, 60 }, enabled: true, focusable: true, .. }, "Files") == 1);
    let slider = kgpui::Aria { has_number: true, has_min: true, has_max: true, has_step: true, number: 1.5, minimum: 0, maximum: 4, step: 0.25, .. };
    assert(s.add_semantic(kgpui::SemanticNode { id: 3, parent: 0, role: kgpui::Role.Slider, bounds: kgpui::Rect { 10, 75, 140, 20 }, enabled: true, focusable: true, aria: slider, .. }, "Zoom", "150%", "Scale", "Alt+Z") == 2);
    let item = kgpui::Aria { selected: 1, active_descendant: true, position: 1, set_size: 2, .. };
    assert(s.add_semantic(kgpui::SemanticNode { id: 4, parent: 1, role: kgpui::Role.ListBoxOption, bounds: kgpui::Rect { 12, 10, 90, 25 }, enabled: true, aria: item, .. }, "文件 & 'x'") == 3);
    assert(s.add_semantic(kgpui::SemanticNode { id: 5, parent: 0, role: kgpui::Role.Button, bounds: kgpui::Rect { 10, 105, 90, 25 }, enabled: true, focusable: true, .. }, "Run <b> \"ok\"") == 4);
    assert(s.describe_field(0, 6, kgpui::Rect { 10, 140, 240, 60 }, "Note", editor, true) == 5);
    assert(s.add_semantic(kgpui::SemanticNode { id: 7, parent: 0, role: kgpui::Role.CheckBox, bounds: kgpui::Rect { 10, 205, 160, 25 }, enabled: true, busy: true, checked: 2, .. }, "Mixed") == 6);
    var html: u8[>..<] = [];
    assert(host.publish(s, html));
    assert(find(html, "aria-activedescendant='kgpui-7-4'") >= 0 && find(html, "aria-checked='mixed'") >= 0);
    assert(find(html, "文件 &amp; &#39;x&#39;") >= 0 && find(html, "Run &lt;b&gt; &quot;ok&quot;") >= 0);
    assert(find(html, "&lt;/textarea&gt;") >= 0 && find(html, "data-anchor='2' data-cursor='4'") >= 0);
    print(html);
    assert(!host.receive(s, "7 1 5 invalid"));
    let press = browser::DomAction { window: 7, epoch: 1, node: 5, kind: kgpui::AccessibleAction.Press, .. };
    var event = press;
    event.window = 8;
    host.window = 8;
    assert(!host.enqueue(s, event));
    host.window = 7;
    assert(!host.enqueue(s, event));
    event = press;
    event.node = 7;
    assert(!host.enqueue(s, event));
    assert(!host.receive(s, "7 1 6 select 2147483648 1"));
    assert(!host.receive(s, "9223372036854775808 1 5 press"));
    assert(!host.receive(s, "7 1 6 value /w=="));
    assert(!host.receive(s, "7 1 6 value !!!!"));
    assert(!host.receive(s, "7 1 3 number NaN"));
    assert(!host.receive(s, "7 1 5 press extra"));
    assert(!host.receive(s, "8 1 5 press") && !host.receive(s, "7 2 5 press"));
    if args().len > 1 {
        loop {
            var line: u8[>..] = [];
            if !read_line(line) { break; }
            assert(host.receive(s, line));
        }
    } else {
        assert(host.receive(s, "7 1 5 press"));
        assert(host.receive(s, "7 1 3 number 1.75"));
        assert(host.receive(s, "7 1 6 value ePCfmIB5"));
        assert(host.receive(s, "7 1 6 select 3 1"));
    }
    let previous = html.len;
    s.nodes[3].next = 4;
    assert(!host.publish(s, html) && host.epoch == 1 && html.len == previous);
    s.nodes[3].next = -1;
    assert(host.drain(s, state, actions) == 4 && actions == [5] && state.focus == 5);
    let number, changed = host.adjust_number(s, 3, 1.5);
    assert(changed && number == 1.75);
    assert(host.edit_field(s, 6, editor) && editor.text == "x😀y" && editor.selection.anchor == 2 && editor.selection.cursor == 1);
    assert(!host.edit_field(s, 6, editor));
    assert(host.receive(s, "7 1 6 value -"));
    assert(host.enqueue(s, press) && host.publish(s, html));
    assert(host.drain(s, state, actions) == 0 && !host.enqueue(s, press));
    event = press;
    event.epoch = 2;
    assert(host.enqueue(s, event));
    s.begin_semantics();
    assert(s.add_semantic(kgpui::SemanticNode { id: 5, parent: -1, role: kgpui::Role.Button, bounds: view, enabled: true, focusable: true, .. }, "New") == 0);
    assert(host.drain(s, state, actions) == 0 && !host.enqueue(s, event));
}

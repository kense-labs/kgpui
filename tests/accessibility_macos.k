import kgpui from "..";
import kgpui.macos;
import ffi;
import std;

fn property(obj: u64, name: const u8[:]) -> u8[>..] {
    ffi::cstr(macos::get(macos::get(obj, name), "UTF8String"))
}
fn press(obj: u64) -> bool {
    macos::flag0(macos::system.msg, obj, macos::selector("accessibilityPerformPress")) != 0
}
fn allowed(obj: u64, name: const u8[:]) -> bool {
    macos::flag1(macos::system.msg, obj, macos::selector("isAccessibilitySelectorAllowed:"), macos::selector(name)) != 0
}
fn publish(s: kgpui::Semantics&, editor: kgpui::Editor&, bounds: kgpui::Rect) {
    s.begin_semantics(9);
    assert(s.add_semantic(kgpui::SemanticNode { id: 1, parent: -1, role: kgpui::Role.Group, bounds: bounds, enabled: true, .. }, "Demo") == 0);
    let r = kgpui::Rect { -20, 10, 100, 60 };
    assert(s.add_semantic(kgpui::SemanticNode { id: 7, parent: 0, role: kgpui::Role.Switch, bounds: r, enabled: true, focusable: true, checked: 1, .. }, "通知") == 1);
    assert(s.add_semantic(kgpui::SemanticNode { id: 8, parent: 0, role: kgpui::Role.Button, bounds: r, enabled: true, busy: true, .. }, "Busy") == 2);
    assert(s.describe_field(0, 9, kgpui::Rect { 20, 80, 120, 80 }, "Title", editor) == 3);
}
fn main() {
    assert(macos::load_appkit());
    let api = macos::system;
    let pool = macos::pool_push(api.push);
    defer macos::pool_pop(api.pop, pool);
    let app = macos::get(macos::cls("NSApplication"), "sharedApplication");
    let view = macos::get(macos::get(macos::cls("NSView"), "new"), "autorelease");
    macos::ax_set_rect(api.msg, view, macos::selector("setFrame:"), macos::AXRect { 0, 0, 150, 100 });
    let prior = macos::get(macos::get(macos::cls("NSAccessibilityElement"), "new"), "autorelease");
    let children = macos::call(macos::cls("NSArray"), "arrayWithObject:", prior);
    macos::set_value(view, "setAccessibilityChildren:", children);
    var host = macos::AccessibilityHost { .. };
    var other = macos::AccessibilityHost { .. };
    var s = kgpui::Semantics { .. };
    var state = kgpui::State { .. };
    var actions: i64[>..<] = [];
    var editor = kgpui::Editor { .. };
    assert(editor.load_text("a👩‍💻b") && editor.select_range(2, 1));
    let bounds = kgpui::Rect { 0, 0, 300, 200 };
    publish(s, editor, bounds);
    assert(host.install(s, bounds, view) && !other.install(s, bounds, view));
    defer host.close();
    let root = macos::get(macos::get(view, "accessibilityChildren"), "firstObject");
    assert(root == host.root && property(root, "accessibilityRole") == "AXGroup");
    s.nodes[3].cursor = 100;
    assert(!host.install(s, bounds, view) && host.attached() && host.root == root);
    s.nodes[3].cursor = 1;
    let nodes = macos::get(root, "accessibilityChildren");
    assert(macos::get(nodes, "count") == 3);
    let toggle = macos::get(macos::get(nodes, "firstObject"), "retain");
    defer macos::notify0(api.msg, toggle, macos::selector("release"));
    let busy = macos::call(nodes, "objectAtIndex:", 1);
    let field = macos::get(nodes, "lastObject");
    assert(property(toggle, "accessibilityRole") == "AXCheckBox" && property(toggle, "accessibilitySubrole") == "AXSwitch");
    assert(property(toggle, "accessibilityLabel") == "通知" && macos::get(macos::get(toggle, "accessibilityValue"), "integerValue") == 1);
    assert(macos::get(toggle, "accessibilityParent") == root);
    let r = macos::ax_rect(api.msg_stret, toggle, macos::selector("accessibilityFrameInParentSpace"));
    assert(r.x == 0 && r.y == 65 && r.w == 40 && r.h == 30);
    assert(allowed(toggle, "accessibilityPerformPress") && !allowed(busy, "accessibilityPerformPress"));
    assert(!press(busy) && !press(root) && !press(field) && press(toggle));
    assert(host.drain(s, state, actions) == 1 && actions[0] == 7 && state.focus == 7);
    assert(macos::flag0(api.msg, field, macos::selector("isAccessibilityFocused")) != 0);
    assert(property(field, "accessibilityValue") == "a👩‍💻b");
    let selected = macos::ax_range(api.msg, field, macos::selector("accessibilitySelectedTextRange"));
    assert(selected.location == 1 && selected.length == 5 && property(field, "accessibilitySelectedText") == "👩‍💻");
    macos::set_value(field, "setAccessibilityFocused:", 1);
    macos::set_value(field, "setAccessibilityValue:", macos::string("a😀b"));
    macos::ax_set_range(api.msg, field, macos::selector("setAccessibilitySelectedTextRange:"), macos::AXRange { 1, 2 });
    assert(host.drain(s, state, actions) == 3 && state.focus == 9);
    assert(host.edit_field(s, 9, editor) && !host.edit_field(s, 9, editor));
    assert(editor.text == "a😀b" && editor.selection.anchor == 1 && editor.selection.cursor == 2 && editor.history.len == 1);
    macos::set_value(field, "setAccessibilityValue:", macos::string("stale"));
    assert(host.drain(s, state, actions) == 1 && !host.edit_field(s, 9, editor));
    assert(editor.undo() && editor.text == "a👩‍💻b");
    assert(press(toggle));
    publish(s, editor, bounds);
    assert(host.drain(s, state, actions) == 0 && host.install(s, bounds, view));
    assert(!press(toggle) && actions.len == 1);
    let fresh = macos::get(macos::get(host.root, "accessibilityChildren"), "lastObject");
    macos::ax_set_range(api.msg, fresh, macos::selector("setAccessibilitySelectedTextRange:"), macos::AXRange { 0, 1 });
    assert(host.drain(s, state, actions) == 1 && host.edit_field(s, 9, editor));
    assert(editor.selection.anchor == 0 && editor.selection.cursor == 1 && editor.text == "a👩‍💻b");
    host.close();
    assert(macos::get(macos::get(view, "accessibilityChildren"), "firstObject") == prior);
    assert(host.install(s, bounds, view));
    let last = macos::get(macos::get(host.root, "accessibilityChildren"), "lastObject");
    macos::set_value(last, "setAccessibilityValue:", macos::string("detached"));
    assert(host.drain(s, state, actions) == 1);
    macos::set_value(view, "setAccessibilityChildren:", children);
    assert(!host.edit_field(s, 9, editor) && editor.text == "a👩‍💻b");
    assert(!host.install(s, bounds, view));
    host.close();
    assert(macos::get(macos::get(view, "accessibilityChildren"), "firstObject") == prior);
    properties(view, bounds);
    print("AppKit semantic tree, clipped frames, edits, numeric adjustments, press and restoration passed");
}

fn properties(view: u64, bounds: kgpui::Rect) {
    var host = macos::AccessibilityHost { .. };
    var s = kgpui::Semantics { .. };
    s.begin_semantics(1);
    assert(s.add_semantic(kgpui::SemanticNode { id: 1, parent: -1, role: kgpui::Role.ListBox, bounds: bounds, enabled: true, focusable: true, .. }, "Choose") == 0);
    let item = kgpui::Aria { selected: 1, expanded: 1, active_descendant: true, level: 3, position: 2, set_size: 5, .. };
    assert(s.add_semantic(kgpui::SemanticNode { id: 2, parent: 0, role: kgpui::Role.ListBoxOption, bounds: bounds, enabled: true, aria: item, .. }, "选项", "", "详情", "⌘F") == 1);
    let slider = kgpui::Aria { has_number: true, has_min: true, has_max: true, has_step: true, number: 2.25, minimum: -1, maximum: 4, step: 0.25, .. };
    assert(s.add_semantic(kgpui::SemanticNode { id: 3, parent: 0, role: kgpui::Role.Slider, bounds: bounds, enabled: true, aria: slider, .. }, "Zoom", "225%") == 2);
    assert(s.add_semantic(kgpui::SemanticNode { id: 4, parent: 0, role: kgpui::Role.CheckBox, bounds: bounds, enabled: true, checked: 2, .. }, "Mixed") == 3);
    assert(host.install(s, bounds, view));
    defer host.close();
    let nodes = macos::get(host.root, "accessibilityChildren");
    let row = macos::get(nodes, "firstObject");
    let bar = macos::call(nodes, "objectAtIndex:", 1);
    let toggle = macos::get(nodes, "lastObject");
    assert(property(row, "accessibilityRole") == "AXRow" && property(row, "accessibilityHelp") == "详情 · ⌘F");
    assert(macos::get(row, "accessibilityDisclosureLevel") == 2 && macos::get(row, "accessibilityIndex") == 1);
    for attr in ["isAccessibilitySelected", "isAccessibilityExpanded", "isAccessibilityFocused"] {
        assert(macos::flag0(macos::system.msg, row, macos::selector(attr)) != 0);
    }
    assert(!allowed(row, "setAccessibilityFocused:") && press(row));
    assert(property(bar, "accessibilityRole") == "AXSlider" && property(bar, "accessibilityValueDescription") == "225%");
    assert(property(macos::get(bar, "accessibilityValue"), "stringValue") == "2.25");
    assert(property(macos::get(bar, "accessibilityMinValue"), "stringValue") == "-1");
    assert(property(macos::get(bar, "accessibilityMaxValue"), "stringValue") == "4");
    assert(macos::get(macos::get(toggle, "accessibilityValue"), "integerValue") == 2);
    var state = kgpui::State { focus: 1, .. };
    var actions: i64[>..<] = [];
    assert(host.drain(s, state, actions) == 1 && actions == [2] && state.focus == 1);
    let inc = "accessibilityPerformIncrement";
    let dec = "accessibilityPerformDecrement";
    assert(allowed(bar, inc) && allowed(bar, dec) && allowed(bar, "setAccessibilityValue:"));
    assert(!allowed(toggle, inc) && !allowed(bar, "setAccessibilitySelectedTextRange:"));
    let msg = macos::system.msg;
    assert(macos::flag0(msg, toggle, macos::selector(inc)) == 0);
    macos::set_value(bar, "setAccessibilityValue:", macos::string("3.5"));
    assert(macos::flag0(msg, bar, macos::selector(inc)) != 0);
    macos::set_value(bar, "setAccessibilityValue:", macos::ax_numeric(3.875));
    assert(macos::flag0(msg, bar, macos::selector(dec)) != 0);
    assert(host.drain(s, state, actions) == 3 && state.focus == 1 && actions == [2]);
    let value, changed = host.adjust_number(s, 3, 2.25);
    assert(changed && value == 3.625);
    let next, again = host.adjust_number(s, 3, 2.25);
    assert(!again && next == 2.25);
    assert(macos::flag0(msg, bar, macos::selector(dec)) != 0);
    s.begin_semantics();
    assert(host.drain(s, state, actions) == 0);
}

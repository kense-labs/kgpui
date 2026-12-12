import kgpui from "..";
import kgpui.macos_windows;
import gfx;
import std;

fn paint(s: windows::Surface&, app: kgpui::App<bool>&, value: u8) {
    var scene = kgpui::Scene { .. };
    scene.draw(s.viewport, s.viewport, kgpui::gray(value), kgpui::Paint.Fill { 0 });
    assert(s.finish_frame(app, scene));
    var pixels: u8[>..] = [];
    assert(s.read_pixels(pixels) && pixels.len > 8 && pixels[4] == value);
}
fn main() {
    if macos_windows::serve() { return; }
    var app = kgpui::App<bool> { .. };
    var a = windows::Surface { .. };
    var b = windows::Surface { .. };
    assert(a.open(app, 1, "First", 156, 108, true));
    defer a.close(app);
    assert(b.open(app, 1, "Second", 140, 124, true));
    defer b.close(app);
    var first = kgpui::Tree { .. };
    var second = kgpui::Tree { .. };
    let root1 = first.add(-1, 1, kgpui::Style { .. });
    let root2 = second.add(-1, 1, kgpui::Style { .. });
    var bar = kgpui::MenuBar { .. };
    let root = bar.add_menu(-1, "Demo");
    let service = bar.add_services(root, "Services");
    let sub = bar.add_menu(root, "工具");
    let item = bar.add_menu_action(sub, "蓝色", 4294967315, "b", kgpui::MenuOptions { checked: true, modifiers: kgpui::MENU_COMMAND, .. });
    let disabled = bar.add_menu_action(sub, "Disabled", 90, "", kgpui::MenuOptions { disabled: true, .. });
    assert(a.set_menus(app, bar));
    bar.items[item].action = 31;
    assert(b.set_menus(app, bar));
    assert(!a.inject_menu(service) && !a.inject_menu(disabled) && !a.inject_menu(-1));
    let keys = [kgpui::Binding { 0, gfx::scancode("R"), 0, 44 }];
    assert(a.inject_click(10, 10) && a.inject_menu(item));
    assert(a.inject_key("R") && a.inject_menu(item));
    assert(first.attach_listener(kgpui::EventListener { owner: root1, id: 47, kind: kgpui::EventKind.KeyDown, phase: kgpui::Phase.Bubble, .. }));
    let ready = a.begin_element_frame(app, first, keys) { id, event =>
        assert(event.current == 1 && event.code == gfx::scancode("R"));
        kgpui::EventReply { action: id, .. }
    };
    assert(ready);
    assert(a.actions == [4294967315, 47, 44, 4294967315]);
    a.paint(app, (a.actions[3] % 256) as u8);
    assert(b.inject_click(10, 10) && b.inject_menu(item));
    assert(b.begin_frame(app, second, keys) && b.actions.len == 1 && b.actions[0] == 31);
    b.paint(app, b.actions[0] as u8);
    assert(kgpui::same_window(app.active, b.owner));
    assert(a.inject_menu(item) && a.begin_frame(app, first, keys) && a.actions.len == 0);
    var empty = kgpui::Scene { .. };
    assert(a.finish_frame(app, empty, false));
    assert(app.activate_window(a.owner));
    assert(a.inject_menu(item));
    bar.items[item].action = 61;
    assert(a.set_menus(app, bar) && a.inject_menu(item));
    bar.items[item].parent = item;
    assert(!a.set_menus(app, bar));
    bar.items[item].parent = sub;
    assert(a.begin_frame(app, first, keys) && a.actions.len == 1 && a.actions[0] == 61);
    a.paint(app, 61);
    assert(a.inject_menu(item) && a.remove_menus(app) && !a.inject_menu(item));
    assert(a.begin_frame(app, first, keys) && a.actions.len == 0 && a.finish_frame(app, empty, false));
    assert(a.set_menus(app, bar) && a.inject_menu(item));
    let owner = a.owner;
    assert(app.close_window(owner));
    assert(!a.set_menus(app, bar) && !a.begin_frame(app, first, keys));
    assert(a.open(app, 1, "Replacement", 128, 88, true) && a.owner.slot == owner.slot && a.owner.generation != owner.generation);
    assert(!a.inject_menu(item) && a.menu_map.len == 0 && a.menu_route.generation == 0);
    assert(a.inject_click(10, 10) && a.begin_frame(app, first, keys) && a.actions.len == 0);
    a.paint(app, 87);
    print("Two AppKit children, ordered keys and menu actions, GPU pixels, replacement, removal and slot reuse passed");
}

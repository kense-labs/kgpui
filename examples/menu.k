import kgpui from "..";
import kgpui.desktop;
import kgpui.macos;
import gfx;
import os;
import std;

fn main() {
    let smoke = args().len > 1;
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("kgpui / Native menus", 320, 144, smoke));
    defer host.close(images);
    var menus = macos::MenuHost { .. };
    var bar = kgpui::MenuBar { .. };
    let app = bar.add_menu(-1, "kgpui");
    let services = bar.add_services(app, "Services");
    let separator = bar.add_separator(app);
    let shortcut = kgpui::MenuOptions { modifiers: kgpui::MENU_COMMAND, .. };
    let quit = bar.add_menu_action(app, "Quit", 4, "q", shortcut);
    let view = bar.add_menu(-1, "View");
    let toggle = bar.add_menu_action(view, "Blue background", 2, "b", shortcut);
    let reset = bar.add_menu_action(view, "Reset", 3, "r", shortcut);
    bar.items[reset].options.disabled = true;
    assert(menus.install(bar));
    defer menus.close();
    var dock = macos::DockHost { .. };
    var model = kgpui::MenuBar { dock: true, .. };
    let blue_item = model.add_menu_action(-1, "Blue background", 2);
    let native_app = macos::get(macos::cls("NSApplication"), "sharedApplication");
    let previous = macos::get(native_app, "delegate");
    assert(dock.install(model));
    defer dock.close();
    assert(macos::call(macos::get(native_app, "delegate"), "applicationDockMenu:", native_app) != 0);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    var scene = kgpui::Scene { .. };
    var bindings: kgpui::Binding[>..<] = [];
    var blue = false;
    var frames = 0;
    while host.begin_frame(tree, bindings) {
        let received = menus.drain(host.actions) + dock.drain(host.actions);
        var done = false;
        for action in host.actions {
            if action == 2 { blue = !blue; }
            if action == 3 { blue = false; }
            if action == 4 { done = true; }
        }
        if received > 0 && !done {
            bar.items[toggle].options.checked = blue;
            bar.items[reset].options.disabled = !blue;
            model.items[blue_item].options.checked = blue;
            assert(menus.install(bar) && dock.install(model));
            host.dirty = true;
        }
        if host.dirty {
            scene.reset();
            let bg = if blue { kgpui::Color { 12, 80, 190 } } else { kgpui::gray(30) };
            scene.draw(host.viewport, host.viewport, bg, kgpui::Paint.Fill { 0 });
            scene.label(host.viewport, kgpui::Rect { 20, 52, 280, 32 }, kgpui::gray(255), "View > Blue background   Cmd+B");
        }
        assert(host.finish_frame(scene, images));
        if smoke {
            let pixels = gfx::read_pixels(gfx::screen());
            assert(pixels.len == 320 * 144 * 4 && pixels[2] == (if frames == 1 || frames >= 3 { 190 } else { 30 }));
            if frames == 0 { assert(!menus.perform(reset) && menus.perform(toggle)); }
            if frames == 1 { assert(blue && menus.perform(reset)); }
            if frames == 2 { assert(!blue && !menus.perform(reset) && dock.perform(blue_item)); }
            if frames == 3 { assert(blue && menus.perform(quit)); }
            assert(frames < 5);
        }
        frames++;
        if done { break; }
    }
    dock.close();
    assert(macos::get(native_app, "delegate") == previous);
    if smoke { assert(frames == 5); print("AppKit main and Dock menu actions, live state and GPU pixel readback passed"); }
}

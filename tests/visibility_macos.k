import kgpui from "..";
import kgpui.desktop;
import kgpui.macos;
import gfx;
import std;
import os;

fn wait_for_window(covered: bool) -> kgpui::WindowVisibility {
    for i in 100 {
        assert(gfx::frame());
        let sample = macos::window_visibility();
        if sample.known && sample.occluded == covered && !sample.minimized { return sample; }
        sleep_ms(10);
    }
    abort("AppKit visibility did not settle");
}
fn paint(host: desktop::Host&, tree: kgpui::Tree&, images: desktop::Images&, value: u8) {
    assert(host.begin_frame(tree, []));
    var scene = kgpui::Scene { .. };
    scene.draw(host.viewport, host.viewport, kgpui::gray(value), kgpui::Paint.Fill { 0 });
    assert(host.finish_frame(scene, images));
}
fn main() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Visibility", 128, 96, false, true));
    defer host.close(images);
    let sample = wait_for_window(true);
    let pool = macos::pool_push(macos::system.push);
    defer macos::pool_pop(macos::system.pop, pool);
    let window = sdl::cocoa_window();
    assert(window != 0 && macos::window_visibility(window).occluded);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    host.set_visibility(sample);
    paint(host, tree, images, 27);
    assert(host.dirty);
    // Order without making the test window key or activating the app.
    macos::notify0(macos::system.msg, window, macos::selector("orderFrontRegardless"));
    host.set_visibility(wait_for_window(false));
    paint(host, tree, images, 63);
    assert(!host.dirty && gfx::read_pixels(gfx::screen())[0] == 63);
    macos::set_value(window, "orderOut:", 0);
    host.set_visibility(wait_for_window(true));
    paint(host, tree, images, 91);
    assert(host.dirty && gfx::read_pixels(gfx::screen())[0] == 63);
    macos::notify0(macos::system.msg, window, macos::selector("orderFrontRegardless"));
    host.set_visibility(wait_for_window(false));
    paint(host, tree, images, 91);
    assert(!host.dirty && gfx::read_pixels(gfx::screen())[0] == 91);
    print("Native NSWindow exposure, order-out, deferred drawing and GPU recovery passed");
}

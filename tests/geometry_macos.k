import kgpui from "..";
import kgpui.macos_windows;
import gfx;
import std;
import os;

fn single() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Geometry", 175, 110, false, true));
    defer host.close(images);
    assert(gfx::frame());
    let g = macos::window_geometry();
    assert(g.valid_geometry() && g.bounds.w == 175 && g.bounds.h == 110);
    var displays: kgpui::DisplayInfo[>..<] = [];
    assert(macos::list_displays(displays));
    var present = false;
    for d in displays { if d.id == g.display { present = true; } }
    assert(present);
    assert(!macos::request_window(kgpui::WindowRequest { kgpui::WindowOp.Resize, 0, 80 }));
    assert(macos::request_window(kgpui::WindowRequest { kgpui::WindowOp.Resize, 220, 125 }));
    for i in 50 {
        assert(gfx::frame());
        let next = macos::window_geometry();
        if next.bounds.w == 220 && next.bounds.h == 125 && next.pixels.x == gfx::screen_size().x && next.pixels.y == gfx::screen_size().y {
            print(displays.len, " displays, logical and pixel bounds, resize passed");
            return;
        }
        sleep_ms(10);
    }
    abort("Native resize did not settle");
}
fn frame(s: windows::Surface&, app: kgpui::App<bool>&, tree: kgpui::Tree&, width: i64, height: i64, shade: u8) {
    var scene = kgpui::Scene { .. };
    for i in 50 {
        assert(s.begin_frame(app, tree, []));
        let g = s.geometry;
        assert(g.valid_geometry());
        let ready = g.bounds.w == width && g.bounds.h == height && s.viewport.w == g.pixels.x && s.viewport.h == g.pixels.y;
        scene.reset();
        scene.draw(s.viewport, s.viewport, kgpui::gray(shade), kgpui::Paint.Fill { 0 });
        assert(s.finish_frame(app, scene));
        if ready {
            var pixels: u8[>..] = [];
            assert(s.read_pixels(pixels) && pixels[0] == shade && pixels.len == (g.pixels.x as i64) * (g.pixels.y as i64) * 4);
            return;
        }
        sleep_ms(10);
    }
    abort("Child resize did not settle");
}
fn multiple() {
    var app = kgpui::App<bool> { .. };
    var a = windows::Surface { .. };
    var b = windows::Surface { .. };
    assert(a.open(app, 1, "Geometry A", 180, 120, true));
    defer a.close(app);
    assert(b.open(app, 1, "Geometry B", 160, 110, true));
    defer b.close(app);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    var displays: kgpui::DisplayInfo[>..<] = [];
    assert(a.list_displays(app, displays) && displays.len > 0);
    frame(a, app, tree, 180, 120, 18);
    assert(a.display_changed && a.geometry_changed);
    frame(b, app, tree, 160, 110, 20);
    let before = b.geometry;
    let resize = kgpui::WindowRequest { kgpui::WindowOp.Resize, 244, 147 };
    assert(a.request_window(app, resize));
    frame(a, app, tree, 244, 147, 40);
    assert(a.geometry_changed && !a.display_changed);
    frame(b, app, tree, 160, 110, 21);
    assert(b.geometry == before && !b.geometry_changed);
    assert(a.request_window(app, kgpui::WindowRequest { kgpui::WindowOp.Move, 140, 160 }));
    frame(a, app, tree, 244, 147, 42);
    assert(a.geometry.bounds.x == 140 && a.geometry.bounds.y == 160);
    // SDL queues style changes while hidden. Acknowledgement is distinct
    // from the geometry the window system has actually applied.
    for op in [kgpui::WindowOp.Maximize, kgpui::WindowOp.Restore, kgpui::WindowOp.Minimize, kgpui::WindowOp.Restore,
               kgpui::WindowOp.EnterFullscreen, kgpui::WindowOp.ExitFullscreen] {
        assert(a.request_window(app, kgpui::WindowRequest { op, 0, 0 }));
    }
    frame(a, app, tree, 244, 147, 43);
    assert(!a.geometry.fullscreen && !a.geometry.maximized && !a.geometry.minimized);
    let old = a.owner;
    a.close(app);
    assert(!a.request_window(app, resize) && !a.list_displays(app, displays) && !a.geometry.valid_geometry());
    assert(a.open(app, 1, "Geometry replacement", 150, 100, true));
    assert(!kgpui::same_window(old, a.owner) && !a.geometry.valid_geometry());
    frame(a, app, tree, 150, 100, 48);
    print("Two window geometries, move, resize, GPU, queued modes and replacement passed");
}
// Run separately on a logged-in desktop. Native transitions can animate
// or briefly move the test window to another Space.
fn await_mode(op: kgpui::WindowOp, minimized: bool, maximized: bool, fullscreen: bool) {
    assert(macos::request_window(kgpui::WindowRequest { op, 0, 0 }));
    var stable = 0;
    for i in 300 {
        assert(gfx::frame());
        let g = macos::window_geometry();
        if g.valid_geometry() && g.minimized == minimized && g.maximized == maximized && g.fullscreen == fullscreen {
            stable++;
            if stable == 8 {
                print("Observed minimized=", g.minimized, " maximized=", g.maximized, " fullscreen=", g.fullscreen, " size=", g.bounds.w, "x", g.bounds.h);
                return;
            }
        } else { stable = 0; }
        sleep_ms(16);
    }
    let g = macos::window_geometry();
    print("Unexpected mode", g.minimized, g.maximized, g.fullscreen, g.bounds.w, g.bounds.h);
    abort("Native window mode did not settle");
}
fn live() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("kgpui window mode test", 320, 200));
    defer host.close(images);
    assert(gfx::frame());
    await_mode(kgpui::WindowOp.Maximize, false, true, false);
    await_mode(kgpui::WindowOp.Maximize, false, true, false);
    await_mode(kgpui::WindowOp.Restore, false, false, false);
    await_mode(kgpui::WindowOp.Minimize, true, false, false);
    await_mode(kgpui::WindowOp.Restore, false, false, false);
    await_mode(kgpui::WindowOp.EnterFullscreen, false, false, true);
    await_mode(kgpui::WindowOp.ExitFullscreen, false, false, false);
}
fn main() {
    if macos_windows::serve() { return; }
    let argv = args();
    if argv.len == 2 && argv[1] == "--live" { live(); return; }
    multiple();
    single();
}

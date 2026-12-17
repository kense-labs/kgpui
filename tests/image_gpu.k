import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    var image = kgpui::RenderImage { .. };
    assert(image.decode_render_png(embed_file("frames.png")));
    var app = kgpui::App<bool> { .. };
    let owner = app.open_window(1);
    var player = kgpui::ImagePlayer { .. };
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Frame playback", 128, 64, true));
    defer host.close(images);
    var scene = kgpui::Scene { .. };
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    var previous = 0;
    for i in 7 {
        let times = [0, 5, 10, 30, 60, 100, 130];
        let indices = [0, 0, 1, 2, 3, 0, 0];
        if i == 6 { assert(image.decode_render_png(embed_file("still.png"))); }
        if i >= 2 { assert(app.poll_timer(times[i]).serial == player.timer && app.take_frame(owner)); }
        let index = app.play_image(owner, player, image, times[i], 4);
        assert(index == indices[i]);
        assert(host.begin_frame(tree, []));
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
        let style = kgpui::ImageStyle { kgpui::Fit.Fill, kgpui::CornerRadii { 10, 0, 8, 2 }, i == 6, 1 };
        let left = kgpui::Rect { 4, 4, 54, 54 };
        let right = kgpui::Rect { 68, 4, 54, 54 };
        assert(scene.paint_image(host.viewport, left, image, 1, style, index));
        assert(scene.paint_image(kgpui::Rect { 64, 0, 33, 64 }, right, image, 2, style, index));
        assert(scene.paint_image(kgpui::Rect { 97, 0, 31, 64 }, right, image, 3, style, index));
        assert(host.finish_frame(scene, images));
        let entry = images.entries.get(1);
        assert(entry && (entry.handle.id == previous) == (i == 1));
        previous = entry.handle.id;
        let pixels = gfx::read_pixels(gfx::screen());
        for y in 64 {
            let row = y * 512;
            assert(pixels[row..row + 256] == pixels[row + 256..row + 512]);
        }
        let start = 4 * (128 * 12 + 10);
        assert(pixels[4 * (128 * 4 + 4)] == 0);
        if i == 6 { assert(pixels[start] == 54 && pixels[start + 1] == 54 && pixels[start + 2] == 54); }
        else if i == 2 { assert(pixels[start] == 127 && pixels[start + 2] == 128); }
        else { assert(pixels[start] == 255 && pixels[start + 1] == 0 && pixels[start + 2] == 0); }
    }
    assert(app.timers.len == 0);
    // Exercise load_asset (file load + same-version cache hit + invalid rejection), upload_asset (same-version skip + stale rejection + resize), and unload_asset.
    let loaded_a = images.load_asset(99, 1, "tests/still.png");
    assert(loaded_a.key == 99 && loaded_a.width > 0 && loaded_a.height > 0);
    let loaded_same = images.load_asset(99, 1, "tests/still.png");
    assert(loaded_same == loaded_a);
    let loaded_bad = images.load_asset(0, 1, "tests/still.png");
    assert(loaded_bad.key == 0);
    let loaded_missing = images.load_asset(100, 1, "tests/does_not_exist.png");
    assert(loaded_missing.key == 0);
    assert(images.unload_asset(99) && !images.unload_asset(99));
    let px1 = [10 as u8, 20, 30, 255];
    let px2 = [40 as u8, 50, 60, 255];
    let a1 = kgpui::Asset { 101, 2, 1, 1 };
    assert(images.upload_asset(a1, px1));
    assert(images.upload_asset(a1, px1));
    assert(!images.upload_asset(kgpui::Asset { 101, 1, 1, 1 }, px2));
    assert(images.upload_asset(kgpui::Asset { 101, 3, 1, 1 }, px2));
    assert(images.upload_asset(kgpui::Asset { 101, 4, 2, 2 }, [0 as u8; 16]));
    let patch = kgpui::Asset { 101, 5, 2, 2 };
    assert(!images.patch_asset(patch, 2, 1, 1, 1, px1));
    assert(!images.patch_asset(patch, 1, 1, 1, 1, px1[..3]));
    assert(!images.patch_asset(kgpui::Asset { 101, 6, 2, 2 }, 1, 1, 1, 1, px1));
    assert(images.patch_asset(patch, 1, 1, 1, 1, px1));
    assert(!images.patch_asset(patch, 1, 1, 1, 1, px2));
    let patched = images.assets.get(101);
    if patched {
        let bytes = gfx::read_pixels(patched.handle);
        assert(bytes.len == 16 && bytes[..12] == [0 as u8; 12] && bytes[12..] == px1[..]);
    } else { assert(false); }
    assert(images.unload_asset(101));
    app.shutdown();
    print("GPU playback, texture reuse, rounded clips, grayscale and replacement passed");
}

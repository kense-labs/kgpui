import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    let font, loaded = kgpui::truetype(embed_file("tiny4.ttf"));
    assert(loaded);
    let faces = [font];
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("glyphs", 160, 100, true));
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    var scene = kgpui::Scene { .. };
    var keys: kgpui::Binding[>..<] = [];
    for frame in 6 {
        assert(host.begin_frame(tree, keys));
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
        let x = if frame == 0 { 10 } else { 20 };
        let red = if frame == 0 { 255 } else { 0 };
        let ink = kgpui::Color { red as u8, 255, 0 };
        let clip = kgpui::Rect { x, 10, 70, 40 };
        scene.label(clip, kgpui::Rect { x, 10, 100, 40 }, ink, "OO", 40, true);
        scene.label(host.viewport, kgpui::Rect { 20, 60, 80, 30 }, kgpui::gray(255), "AA", 30, true);
        let rev = if frame < 3 { 1 } else { 2 };
        let scale = if frame < 4 { 1 } else { 2 };
        let fonts = desktop::Fonts { faces: faces, revision: rev, scale: scale, .. };
        assert(host.finish_frame(scene, images, 0, fonts));
        let stats = images.glyphs;
        let warm = frame == 1 || frame == 2 || frame == 5;
        assert(stats.uploads == (if warm { 0 } else { 2 }));
        assert(stats.hits == 4 - stats.uploads && stats.spills == 0);
        assert(stats.bytes == (if warm { 0 } else { 7328 * scale * scale }));
        assert(stats.fallbacks == 0);
        let pixels = gfx::read_pixels(gfx::screen());
        let p = ((10 + 4) * 160 + x + 4) * 4;

        assert(pixels[p] == red && pixels[p + 1] == 255 && pixels[p + 2] == 0);
        assert(pixels[4 * (26 * 160 + x + 16) + 1] == 0);
        assert(pixels[4 * (14 * 160 + x + 68) + 1] == 255);
        assert(pixels[4 * (14 * 160 + x + 71) + 1] == 0);
        assert(pixels[4 * (78 * 160 + 32) + 1] == 255);
    }
    // Four distinct masks larger than half a page in both dimensions pin
    // all four sheets. The fifth label must spill without erasing earlier draws.
    let fonts = desktop::Fonts { faces: faces, revision: 3, .. };
    assert(host.begin_frame(tree, keys));
    scene.reset();
    scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
    for i in 5 {
        let clip = kgpui::Rect { i * 30, 0, 30, 60 };
        let size = 400 + i;
        let r = kgpui::Rect { i * 30, 0, size, size };
        scene.label(clip, r, kgpui::gray((40 + 40 * i) as u8), "O", size, true);
    }
    assert(host.finish_frame(scene, images, 0, fonts));
    assert(images.glyphs.uploads == 4 && images.glyphs.spills == 1 && images.glyphs.fallbacks == 0);
    assert(images.glyphs.recycled == 0 && images.entries.contains(-1));
    block {
        let pixels = gfx::read_pixels(gfx::screen());
        for i in 5 { assert(pixels[4 * (10 * 160 + i * 30 + 5)] == 40 + 40 * i); }
    }
    // New frame. Pin the first page with a hit, then reuse an older page.
    assert(host.begin_frame(tree, keys));
    scene.reset();
    for i in 2 {
        let size = 400 + 4 * i;
        let r = kgpui::Rect { i * 40, 0, size, size };
        scene.label(host.viewport, r, kgpui::gray(255), "O", size, true);
    }
    assert(host.finish_frame(scene, images, 0, fonts));
    assert(images.glyphs.recycled == 1 && images.glyphs.hits == 1 && images.glyphs.uploads == 1);
    assert(images.glyphs.spills == 0 && !images.entries.contains(-1));
    scene.reset();
    for i in 120 {
        assert(host.begin_frame(tree, keys));
        assert(host.finish_frame(scene, images));
        if i == 118 { assert(images.sheets[0].id != 0); }
    }
    for sheet in images.sheets { assert(sheet.id == 0); }
    assert(host.begin_frame(tree, keys));
    scene.label(host.viewport, host.viewport, kgpui::gray(255), "O", 40, true);
    scene.label(host.viewport, host.viewport, kgpui::gray(255), "Z", 16, true);
    assert(host.finish_frame(scene, images, 0, fonts));
    assert(images.glyphs.uploads == 1 && images.glyphs.fallbacks == 1);
    host.close(images);
    print("Atlas reuse, tint, clipping, scale, spill, eviction and GPU pixels passed");
    for sheet in images.sheets { assert(sheet.id == 0); }
}

import kgpui from "..";
import kgpui.desktop;
import gfx;
import std;
fn main() {
    let font, ok = kgpui::truetype(embed_file("hebrew.ttf"));
    assert(ok);
    let faces = [font];
    let fonts = desktop::Fonts { faces: faces, revision: 1, .. };
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("RTL atlas", 100, 100, true));
    defer host.close(images);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    var scene = kgpui::Scene { .. };
    let first = kgpui::Rect { 0, 0, 100, 50 };
    let second = kgpui::Rect { 0, 50, 100, 50 };
    for pass in 2 {
        assert(host.begin_frame(tree, []));
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
        // These source strings have identical visual glyphs in hebrew.ttf.
        scene.label(first, first, kgpui::gray(255), "אב", 40, true, false, true);
        scene.label(second, second, kgpui::gray(255), "OA", 40, true);
        assert(host.finish_frame(scene, images, 0, fonts));
        assert(images.glyphs.fallbacks == 0 && images.glyphs.uploads == (if pass == 0 { 2 } else { 0 }));
        let pixels = gfx::read_pixels(gfx::screen());
        assert(pixels[..20000] == pixels[20000..]);
        var ink = 0;
        for i in 5000 { if pixels[4 * i] != 0 { ink++; } }
        assert(ink > 50);
    }
    let arabic, ready = kgpui::truetype(embed_file("arabic.ttf"));
    assert(ready && host.begin_frame(tree, []));
    let group = [arabic];
    let arabic_fonts = desktop::Fonts { faces: group, revision: 2, .. };
    scene.reset();
    scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
    scene.label(first, first, kgpui::gray(255), "ببب", 40, true, false, true);
    scene.label(second, second, kgpui::gray(255), "OAB", 40, true);
    assert(host.finish_frame(scene, images, 0, arabic_fonts));
    assert(images.glyphs.fallbacks == 0 && images.glyphs.uploads == 6);
    let rendered = gfx::read_pixels(gfx::screen());
    var reference: u8[>..<] = [];
    reference.append(rendered);
    assert(rendered[..20000] == rendered[20000..]);
    let connected, loaded = kgpui::truetype(embed_file("cursive.ttf"));
    assert(loaded && host.begin_frame(tree, []));
    let chain = [connected];
    let connected_fonts = desktop::Fonts { faces: chain, revision: 3, .. };
    scene.reset();
    scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
    scene.label(first, first, kgpui::gray(255), "ببب", 40, true, false, true);
    scene.label(second, second, kgpui::gray(255), "OAB", 40, true);
    assert(host.finish_frame(scene, images, 0, connected_fonts));
    let joined = gfx::read_pixels(gfx::screen());
    assert(images.glyphs.fallbacks == 0 && joined[..20000] != joined[20000..]);
    var covered = 0;
    for i in 5000 { if joined[4 * i] != 0 { covered++; } }
    assert(covered > 50);
    // Select a face from a shared collection and render through the same
    // atlas as the standalone reference. New revisions invalidate old tiles.
    let data = embed_file("family.ttc");
    let latin, latin_ok = kgpui::truetype(data);
    let rtl, rtl_ok = kgpui::truetype(data, 4);
    assert(latin_ok && rtl_ok && host.begin_frame(tree, []));
    let catalog = [latin, rtl];
    let index = kgpui::match_font(catalog, "Arabic");
    assert(index == 1);
    let selected = [catalog[index]];
    let collection = desktop::Fonts { faces: selected, revision: 4, .. };
    scene.reset();
    scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
    scene.label(first, first, kgpui::gray(255), "ببب", 40, true, false, true);
    scene.label(second, second, kgpui::gray(255), "OAB", 40, true);
    assert(host.finish_frame(scene, images, 0, collection));
    let from_collection = gfx::read_pixels(gfx::screen());
    assert(images.glyphs.fallbacks == 0 && images.glyphs.uploads == 6);
    assert(from_collection == reference);
    let cubic, c1 = kgpui::truetype(embed_file("cubic.otf"));
    let variable, c2 = kgpui::truetype(embed_file("cubic2.otf"));
    assert(c1 && c2);
    reference.clear();
    for pass in 2 {
        let compact = [if pass == 0 { cubic } else { variable }];
        let outline_font = desktop::Fonts { faces: compact, revision: 5 + pass, .. };
        assert(host.begin_frame(tree, []));
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
        scene.label(first, first, kgpui::gray(255), "ABC", 32, true, false, true);
        scene.label(second, second, kgpui::gray(255), "CBE", 32, true, false, true);
        assert(host.finish_frame(scene, images, 0, outline_font));
        let pixels = gfx::read_pixels(gfx::screen());
        assert(images.glyphs.fallbacks == 0 && images.glyphs.uploads >= 4);
        assert(pixels[..20000] == pixels[20000..]);
        var ink = 0;
        for i in 5000 { if pixels[4 * i] != 0 { ink++; } }
        assert(ink > 500);
        if pass == 0 { reference.append(pixels); }
        else { assert(reference == pixels); }
    }
    let axes, axis_ok = kgpui::truetype(embed_file("variable.otf"));
    assert(axis_ok);
    var previous_ink = 0;
    for pass in 3 {
        let weight = if pass == 0 { 400 } else { 700 };
        let instance, ready_axis = axes.font_instance([kgpui::AxisSetting { "wght", weight }]);
        assert(ready_axis && host.begin_frame(tree, []));
        let chosen = [instance];
        let axis_fonts = desktop::Fonts { faces: chosen, revision: if pass == 0 { 7 } else { 8 }, .. };
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
        scene.label(first, first, kgpui::gray(255), "A", 40, true, false, true);
        assert(host.finish_frame(scene, images, 0, axis_fonts));
        let pixels = gfx::read_pixels(gfx::screen());
        var ink = 0;
        for i in 5000 { if pixels[4 * i] != 0 { ink++; } }
        assert(images.glyphs.fallbacks == 0 && images.glyphs.uploads == (if pass == 2 { 0 } else { 1 }));
        if pass == 0 { assert(ink > 500); }
        else if pass == 1 { assert(ink > previous_ink + 150); }
        else { assert(ink == previous_ink && images.glyphs.hits == 1); }
        previous_ink = ink;
    }
    let quadratic, quad_ok = kgpui::truetype(embed_file("quadratic.ttf"));
    assert(quad_ok);
    for pass in 3 {
        let weight = if pass == 0 { 100 } else { 700 };
        let instance, available = quadratic.font_instance([kgpui::AxisSetting { "wght", weight }]);
        assert(available && host.begin_frame(tree, []));
        let chosen = [instance];
        let fonts_gvar = desktop::Fonts { faces: chosen, revision: if pass == 0 { 9 } else { 10 }, .. };
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
        scene.label(first, first, kgpui::gray(255), "A", 40, true, false, true);
        scene.label(second, second, kgpui::gray(255), "B", 40, true, false, true);
        assert(host.finish_frame(scene, images, 0, fonts_gvar));
        let pixels = gfx::read_pixels(gfx::screen());
        var one = 0;
        var two = 0;
        for i in 5000 {
            if pixels[4 * i] != 0 { one++; }
            if pixels[20000 + 4 * i] != 0 { two++; }
        }
        assert(one == (if pass == 0 { 480 } else { 768 }) && two == 2 * one);
        assert(images.glyphs.fallbacks == 0 && images.glyphs.uploads == (if pass == 2 { 0 } else { 2 }));
    }
    let coupled, found = kgpui::truetype(embed_file("mapped.ttf"));
    assert(found);
    for pass in 2 {
        let setting = kgpui::AxisSetting { "wdth", if pass == 0 { 100 } else { 150 } };
        let mapped, applied = coupled.font_instance([kgpui::AxisSetting { "wght", 550 }, setting]);
        assert(applied && host.begin_frame(tree, []));
        let selected_faces = [mapped];
        let alternate = desktop::Fonts { faces: selected_faces, revision: 11 + pass, .. };
        scene.reset();
        scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
        scene.label(first, first, kgpui::gray(255), "A", 40, true, false, true);
        scene.label(second, second, kgpui::gray(255), "C", 40, true, false, true);
        assert(host.finish_frame(scene, images, 0, alternate));
        let pixels = gfx::read_pixels(gfx::screen());
        assert(images.glyphs.fallbacks == 0 && images.glyphs.uploads == 2 - pass);
        assert((pixels[..20000] == pixels[20000..]) == (pass == 1));
    }
    let accent, available = kgpui::truetype(embed_file("fallback.ttf"));
    assert(available && host.begin_frame(tree, []));
    let accents = [accent];
    let normalized = desktop::Fonts { faces: accents, revision: 13, .. };
    scene.reset();
    scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
    scene.label(first, first, kgpui::gray(255), "Á", 40, true, false, true);
    scene.label(second, second, kgpui::gray(255), "Á", 40, true, false, true);
    assert(host.finish_frame(scene, images, 0, normalized));
    let result = gfx::read_pixels(gfx::screen());
    assert(result[..20000] == result[20000..]);
    var ink = 0;
    for i in 5000 { if result[4 * i] != 0 { ink++; } }
    assert(ink > 0 && images.glyphs.fallbacks == 0 && images.glyphs.uploads == 2);
    let devanagari_face, present = kgpui::truetype(embed_file("devanagari.ttf"));
    assert(present && host.begin_frame(tree, []));
    let indic = [devanagari_face];
    let devanagari_fonts = desktop::Fonts { faces: indic, revision: 14, .. };
    scene.reset();
    scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
    scene.label(first, first, kgpui::gray(255), "क्षि", 40, true, false, true);
    scene.label(second, second, kgpui::gray(255), "LX", 40, true, false, true);
    assert(host.finish_frame(scene, images, 0, devanagari_fonts));
    let rendered = gfx::read_pixels(gfx::screen());
    assert(rendered[..20000] == rendered[20000..]);
    var coverage = 0;
    for i in 5000 { if rendered[4 * i] != 0 { coverage++; } }
    assert(coverage > 0 && images.glyphs.fallbacks == 0 && images.glyphs.uploads == 2);
    scene.reset();
    scene.label(first, first, kgpui::gray(255), "אב", 40, true, false, true);
    scene.label(first, first, kgpui::gray(255), "OA", 40, true);
    assert(scene.rasterize_label(0, font, 1, 1));
    assert(scene.rasterize_label(1, font, 2, 1));
    assert(scene.bytes[..6] == "אבOA" && scene.bytes[6..20006] == scene.bytes[20006..]);
    // Built-in ui::font ellipsis fallback + Paint.Path (fill polygon & rotating polyline) + visual_key.
    assert(host.begin_frame(tree, []));
    scene.reset();
    scene.draw(host.viewport, host.viewport, kgpui::gray(0), kgpui::Paint.Fill { 0 });
    scene.label(first, kgpui::Rect { 0, 0, 32, 24 }, kgpui::gray(255), "VeryLongTruncatedLabel", 0, true, true);
    scene.label(first, kgpui::Rect { 0, 24, 2, 24 }, kgpui::gray(255), "TooNarrow", 0, true, true);
    scene.path(second, kgpui::Rect { 0, 50, 40, 40 }, kgpui::gray(255), [kgpui::Point { 0, -10 }, kgpui::Point { 10, 10 }, kgpui::Point { -10, 10 }], 0);
    scene.path(second, kgpui::Rect { 50, 50, 40, 40 }, kgpui::gray(200), [kgpui::Point { -8, 0 }, kgpui::Point { 8, 0 }], 2, 1.0);
    assert(host.finish_frame(scene, images, 0.25));
    var ed = kgpui::Editor { .. };
    var lay = kgpui::TextLayout { .. };
    assert(ed.load_text("AאבB") && lay.shape_line(ed, [0 as f32, 10, 30, 20, 20, 10, 30, 40], 20));
    assert(desktop::visual_key(lay, ed, gfx::scancode("Right") as i32, 0));
    assert(!desktop::visual_key(lay, ed, gfx::scancode("Right") as i32, gfx::MOD_CTRL));
    assert(!desktop::visual_key(lay, ed, gfx::scancode("A") as i32, 0));
    print("Coupled axes, variable TrueType and CFF2, RTL atlas, warm reuse, GPU pixels, bitmap equivalence and semantic bytes passed");
}

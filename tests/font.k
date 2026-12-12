import kgpui from "..";
import std;
fn main() {
    let data = embed_file("tiny4.ttf");
    let f, ok = kgpui::truetype(data);
    assert(ok && f.units == 1000 && f.ascent == 800 && f.descent == -200);
    assert(f.glyph_id(79) == 2 && f.glyph_id(65) == 3 && f.glyph_id(0x10000) == 0);
    assert(f.glyph_id(90) == 0 && f.glyph_advance(4) == 1000 && f.glyph_advance(5) == 0);
    let wide, valid = kgpui::truetype(embed_file("tiny12.ttf"));
    assert(valid && wide.glyph_id(0x10000) == 4 && wide.glyph_id(0x10001) == 0);
    for n in data.len {
        let partial, accepted = kgpui::truetype(data[..n]);
        if accepted { assert(partial.glyph_id(79) == 2); }
    }
    var path = kgpui::SvgPath { .. };
    let origin = kgpui::Point { 0, 10 };
    assert(f.glyph_path(1, origin, 10, path) && path.points.len == 0);
    assert(f.glyph_path(3, origin, 10, path) && path.points.len > 5);
    assert(f.glyph_path(4, origin, 10, path) && path.starts.len == 4);
    assert(!f.glyph_path(5, origin, 10, path) && path.starts.len == 4);
    var bad = f;
    var bytes = [0 as u8; 512];
    for i in f.outlines.len { bytes[i] = f.outlines[i]; }
    let child = f.tt_location(4) + 13;
    bytes[child] = 4;
    bad.outlines = bytes;
    assert(!bad.glyph_path(4, origin, 10, path));
    var scene = kgpui::Scene { .. };
    let box = kgpui::Rect { 0, 0, 10, 10 };
    scene.label(box, box, kgpui::gray(55), "O", 10);
    scene.label(box, box, kgpui::gray(0), "Z");
    assert(!scene.rasterize_label(1, f, 1, 0) && scene.bytes.len == 2);
    assert(scene.rasterize_label(0, f, 1, 0));
    assert(scene.bytes[..2] == "OZ" && scene.commands.len == 2);
    match scene.commands[0].paint {
        Image im => {
            assert(im.start == 2 && im.width == 10 && im.height == 10);
            for y in 10 {
                for x in 10 {
                    let a = scene.bytes[im.start + 4 * (10 * y + x) + 3];
                    let hole = x >= 2 && x < 6 && y >= 2 && y < 6;
                    assert((a == 255) == (x < 8 && y < 8 && !hole));
                }
            }
        },
        _ => { assert(false); },
    }
    print("TrueType mapping, contours, composites and label pixels passed");
}

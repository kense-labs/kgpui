import kgpui from "..";
fn main() {
    mixed_fonts();
    let f, ok = kgpui::truetype(embed_file("shaping.ttf"));
    assert(ok);
    var scene = kgpui::Scene { .. };
    let rect = kgpui::Rect { 0, 0, 100, 100 };
    // The ligature fits the box. Its two source glyphs would require twice the width.
    scene.label(rect, rect, kgpui::gray(255), "AO", 100, true, true);
    scene.label(rect, rect, kgpui::gray(255), "B", 100, true);
    assert(scene.rasterize_label(0, f, 1, 0));
    assert(scene.rasterize_label(1, f, 2, 0));
    assert(scene.bytes[..3] == "AOB" && scene.bytes.len == 80003);
    assert(scene.bytes[3..40003] == scene.bytes[40003..]);
    scene.reset();
    let tight = kgpui::Rect { 0, 0, 190, 100 };
    scene.label(tight, tight, kgpui::gray(255), "AA", 100, true, true);
    assert(scene.rasterize_label(0, f, 3, 0));
    // The left edge of the second glyph moves ten pixels into the box.
    assert(scene.bytes[2 + 4 * (79 * 190 + 92) + 3] > 0);
}

fn mixed_fonts() {
    let primary, ok = kgpui::truetype(embed_file("shaping.ttf"));
    let other, valid = kgpui::truetype(embed_file("fallback.ttf"));
    assert(ok && valid);
    let faces = [primary, other];
    let rect = kgpui::Rect { 0, 0, 30, 32 };
    var scene = kgpui::Scene { .. };
    scene.label(rect, rect, kgpui::gray(255), "O中", 20, true);
    assert(!scene.rasterize_label(0, primary, 1, 0));
    assert(scene.bytes.len == 4 && scene.commands.len == 1);
    assert(scene.rasterize_label_fonts(0, faces, 1, 0));
    // Both rings end on y=22. Their outer heights are 16 and 8 pixels.
    for y in 32 {
        let primary_pixel = scene.bytes[4 + 4 * (y * 30 + 1) + 3];
        let fallback_pixel = scene.bytes[4 + 4 * (y * 30 + 21) + 3];
        assert((primary_pixel > 0) == (y >= 6 && y < 22));
        assert((fallback_pixel > 0) == (y >= 14 && y < 22));
    }
    scene.reset();
    scene.label(rect, rect, kgpui::gray(255), "AAAA", 20, true, true);
    scene.label(rect, rect, kgpui::gray(255), "A…", 20, true);
    assert(scene.rasterize_label_fonts(0, faces, 1, 1));
    assert(scene.rasterize_label_fonts(1, faces, 2, 1));
    let start = 8;
    let middle = start + 30 * 32 * 4;
    assert(scene.bytes[..start] == "AAAAA…" && scene.bytes[start..middle] == scene.bytes[middle..]);
}

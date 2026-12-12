import kgpui from "..";
fn main() {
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

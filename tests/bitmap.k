import kgpui from "..";
import std;
fn main() {
    let icon = embed_file("sizes.ico");
    let bmp = embed_file("runs.bmp");
    var image = kgpui::RenderImage { .. };
    assert(image.decode_image(icon) && image.width == 16 && image.pixels[0] == 16);
    assert(image.decode_render_ico(icon, 8) && image.width == 8 && image.pixels[0] == 8);
    assert(image.decode_render_ico(icon, 9) && image.width == 16);
    assert(image.decode_render_ico(icon, 24) && image.width == 32 && image.pixels[15] == 0);
    assert(image.decode_render_ico(icon, 64) && image.width == 32);
    assert(image.decode_image(bmp) && image.width == 19 && image.height == 3);
    let revision = image.revision;
    for i in icon.len { assert(!image.decode_image(icon[..i])); }
    for i in bmp.len { assert(!image.decode_image(bmp[..i])); }
    var bad: u8[>..<] = [];
    bad.append(bmp);
    // Invalid palette length, absolute run, delta, encoded run and terminator.
    for i in [10, 14, 20, 24, 26, 28, 30, 46, 119, 134, 135, 136, 139] {
        bad[i] = 255;
        assert(!image.decode_image(bad));
        bad[i] = bmp[i];
    }
    bad.clear();
    bad.append(icon);
    for i in [4, 17, 21, 38, 39, 53] {
        bad[i] = 255;
        assert(!image.decode_image(bad));
        bad[i] = icon[i];
    }
    assert(image.revision == revision && kgpui::image_revision(image.pixels) == revision);
    print("Icon selection, DIB masks, run bounds, truncation and replacement passed");
}

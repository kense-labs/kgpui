import kgpui from "..";
import base64;
import os;
import std;
fn main() {
    var metadata: u8[>..<] = [73, 73, 42, 0, 8, 0, 0, 0, 1, 0, 18, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0];
    assert(kgpui::exif_orientation(metadata) == 6);
    for i in metadata.len { assert(kgpui::exif_orientation(metadata[..i]) == 1); }
    for i in [0, 2, 4, 7, 8, 10, 12, 14, 17, 18, 19] {
        let save = metadata[i];
        metadata[i] = 255;
        assert(kgpui::exif_orientation(metadata) == 1);
        metadata[i] = save;
    }
    var stored: u8[>..<] = [];
    var image = kgpui::RenderImage { .. };
    var good = 0;

    loop {
        var line: u8[>..] = [];
        if !read_line(line) { break; }
        var end = 0;
        while end < line.len && line[end] != 32 { end++; }
        assert(end < line.len);
        var data: u8[>..] = [];
        assert(base64::decode(data, line[..end]));
        var raw: u8[>..<] = [];
        if good < 16 {
            let w, h, valid = kgpui::decode_png(raw, data);
            assert(valid && w == 13 && h == 7);
        } else {
            let w, h, valid = kgpui::decode_jpeg(raw, data);
            assert(valid && w == 13 && h == 7);
        }
        if good % 16 == 0 { stored.clear(); stored.append(raw); }
        assert(raw == stored);
        let ok = image.decode_image(data);
        var pixels: u8[>..] = [];
        assert(base64::decode(pixels, line[end + 1..]));
        if !ok || image.pixels != pixels { print("failed ", good); }
        let swap = good % 8 >= 4;
        assert(image.width == (if swap { 7 } else { 13 }) && image.height == (if swap { 13 } else { 7 }));
        assert(image.revision == kgpui::image_revision(pixels));
        assert(ok && image.frames.len == 1 && image.pixels == pixels);
        good++;
    }
    assert(good == 32);
    print(good, " JPEG and PNG orientation cases passed");
}

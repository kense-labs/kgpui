import kgpui from "..";
import base64;
import os;
import std;
fn main() {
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
        let ok = image.decode_image(data);
        var pixels: u8[>..] = [];
        assert(base64::decode(pixels, line[end + 1..]));
        if !ok || image.pixels != pixels { print("failed ", good); }
        assert(ok && image.pixels == pixels);
        let stride = image.width * image.height * 4;
        for i in image.frames.len {
            var hash = 1;
            for v in pixels[i * stride..(i + 1) * stride] { hash = (hash * 1021 + v) % 4503599627370449; }
            assert(image.frames[i].revision == hash);
        }
        if good >= 168 {
            let repeats = (good - 168) % 3;
            assert(image.frames.len == 5 && image.plays == repeats);
        } else { assert(image.frames.len == 1 && image.plays == 1); }
        good++;
    }
    assert(good == 228);
    print(good, " WebP reference images passed");
}

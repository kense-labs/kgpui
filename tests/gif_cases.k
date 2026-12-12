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
        if good < 84 {
            let repeats = good % 3;
            assert(image.frames.len == 5 && image.plays == (if repeats == 0 { 0 } else { repeats + 1 }));
        } else { assert(image.frames.len == 1 && image.plays == 1); }
        good++;
    }
    assert(good == 96);
    print(good, " GIF reference images passed");
}

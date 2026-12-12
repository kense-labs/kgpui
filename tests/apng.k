import kgpui from "..";
import base64;
import os;
import std;
fn main() {
    var image = kgpui::RenderImage { .. };
    var good = 0;
    var bad = 0;
    loop {
        var line: u8[>..] = [];
        if !read_line(line) { break; }
        var end = 0;
        while end < line.len && line[end] != 32 { end++; }
        assert(end < line.len);
        var data: u8[>..] = [];
        assert(base64::decode(data, line[..end]));
        let old = kgpui::image_revision(image.pixels);
        let ok = image.decode_render_png(data);
        if line[end + 1] == '-' {
            assert(!ok && kgpui::image_revision(image.pixels) == old);
            bad++;
        } else {
            var pixels: u8[>..] = [];
            assert(base64::decode(pixels, line[end + 1..]));
            assert(ok && image.frames.len == 6 && image.plays == good && image.pixels == pixels);
            good++;
        }
    }
    assert(good == 192 && bad == 72);
    print(good, " six-frame APNG composites and ", bad, " rejected streams passed");
}

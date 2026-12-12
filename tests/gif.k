import kgpui from "..";
import std;

// Pack literal codes across all ten widths. Stay at 12 bits for a
// further 200 entries, clear, then reference a freshly defined string.
fn saturation() {
    var stream: u8[>..<] = [];
    var bits = 0;
    var count = 0;
    for i in 4306 {
        let code = if i == 0 || i == 4301 { 4 } else if i == 4304 { 6 } else if i == 4305 { 5 } else { i % 4 };
        var width = if i == 4305 { 4 } else { 3 };
        if i <= 4301 {
            while width < 12 && i + 4 >= 1 << width { width++; }
        }
        bits |= code << count;
        count += width;
        while count >= 8 {
            stream.push((bits & 255) as u8);
            bits >>= 8;
            count -= 8;
        }
    }
    if count > 0 { stream.push(bits as u8); }
    var out: u8[>..<] = [];
    assert(kgpui::gif_lzw(out, stream, 2, 4304));
    for i in 4300 { assert(out[i] == (i + 1) % 4); }
    for i in 4 { assert(out[4300 + i] == 2 + i % 2); }
}
fn main() {
    saturation();
    var out: u8[>..<] = [];
    let repeat = [140 as u8, 95];
    assert(kgpui::gif_lzw(out, repeat, 2, 6));
    for i in 6 { assert(out[i] == 1); }
    assert(!kgpui::gif_lzw(out, repeat, 2, 5));
    assert(!kgpui::gif_lzw(out, repeat, 2, 7));
    assert(!kgpui::gif_lzw(out, [60 as u8, 1], 2, 1));
    assert(!kgpui::gif_lzw(out, [52 as u8, 1], 2, 1));
    let data = embed_file("tiles.gif");
    var image = kgpui::RenderImage { .. };
    assert(image.decode_image(data) && image.width == 48 && image.height == 35);
    for i in 5 { assert(image.frames[i].end_us == (i + 1) * (i + 2) * 5000); }
    let revision = image.revision;
    var broken: u8[>..<] = [];
    broken.append(data);
    // Version, canvas dimensions, loop block, disposal, patch bounds,
    // LZW minimum width and trailer.
    for pos in [3, 7, 9, 39, 47, 60, 62, 64, 66, 68, data.len - 1] {
        broken[pos] = 255;
        assert(!image.decode_image(broken));
        broken[pos] = data[pos];
    }
    for i in data.len { assert(!image.decode_image(data[..i])); }
    assert(image.frames.len == 5 && image.revision == revision && image.pixels.len == 33600);
    assert(image.sample_image(149999).index == 4 && image.sample_image(150000).index == 0);
    print(data.len, " truncated GIFs rejected, LZW growth, deferred clear and special codes passed");
}

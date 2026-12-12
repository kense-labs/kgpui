import kgpui from "..";
import std;

fn main() {
    let data = embed_file("pattern.jpg");
    var pixels: u8[>..<] = [17];
    for i in data.len {
        let w, h, ok = kgpui::decode_jpeg(pixels, data[..i]);
        assert(!ok && w == 0 && h == 0 && pixels.len == 1 && pixels[0] == 17);
    }
    var image = kgpui::RenderImage { .. };
    assert(image.decode_image(embed_file("still.png")));
    assert(image.decode_image(data) && image.width == 48 && image.height == 35 && image.frames.len == 1);
    let revision = image.revision;
    var broken: u8[>..<] = [];
    for b in data { broken.push(b); }
    // Break the quantizer, frame precision, Huffman tree, restart sequence
    // and scan component ID independently.
    for tag in [219, 194, 196, 208, 218] {
        var pos = 0;
        while data[pos] != 255 || data[pos + 1] != tag { pos++; }
        pos += if tag == 208 { 1 } else if tag == 194 { 4 } else { 5 };
        broken[pos] = if tag == 219 { 0 } else { 255 };
        assert(!image.decode_image(broken));
        assert(image.revision == revision && kgpui::image_revision(image.pixels) == revision);
        broken[pos] = data[pos];
    }
    print(data.len, " truncated JPEGs and corrupt markers rejected");
}

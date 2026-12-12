import kgpui from "..";
import std;
fn main() {
    let data = embed_file("layers.webp");
    var image = kgpui::RenderImage { .. };
    assert(image.decode_image(data) && image.frames.len == 5 && image.width == 32 && image.height == 19);
    let revision = image.revision;
    let pixels = kgpui::image_revision(image.pixels);
    for i in data.len { assert(!image.decode_image(data[..i])); }
    var broken: u8[>..<] = [];
    broken.append(data);
    // RIFF header, canvas, animation header, frame bounds and payload size.
    for i in [0, 4, 8, 16, 25, 29, 30, 34, 48, 54, 57, 60, 63, 72] {
        broken[i] = 255;
        assert(!image.decode_image(broken));
        broken[i] = data[i];
    }
    // Unrecognized chunks are skipped. Renaming the first frame leaves four.
    broken[44] = 88;
    var other = kgpui::RenderImage { .. };
    assert(other.decode_image(broken) && other.frames.len == 4);
    // Exercise both entropy decoders through valid static RIFF headers.
    // The first animation frame has ALPH followed by VP8. The next uses VP8L.
    let second = 52 + kgpui::webp_size(data, 48);
    for start in [76 + kgpui::webp_size(data, 72) + 1, second + 24] {
        let size = kgpui::webp_size(data, start + 4);
        for i in 32 {
            let bytes = 2 * i;
            assert(bytes < size);
            broken.clear();
            broken.append(data[..12]);
            broken.append(data[start..start + 8 + bytes]);
            for at in [4, 16] {
                broken[at] = (broken.len - at - 4) as u8;
                for j in 1..4 { broken[at + j] = 0; }
            }
            assert(!image.decode_image(broken));
        }
    }
    assert(image.revision == revision && kgpui::image_revision(image.pixels) == pixels);
    assert(image.sample_image(239999).index == 4 && image.sample_image(240000).index == 0);
    print(data.len, " truncated WebP inputs, invalid chunks and atomic replacement passed");
}

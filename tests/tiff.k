import kgpui from "..";
import std;
fn main() {
    let data = embed_file("planes.tif");
    var image = kgpui::RenderImage { .. };
    assert(image.decode_image(data) && image.width == 37 && image.height == 29);
    let revision = image.revision;
    var page = kgpui::TiffPage { .. };
    assert(page.tiff_directory(data) && page.predict && page.separate && page.tiled);
    assert(page.cols == 3 && page.rows == 2 && page.tags[324].n == 18);
    for i in data.len { assert(!image.decode_image(data[..i])); }
    var bad: u8[>..<] = [];
    bad.append(data);
    let directory = kgpui::exif_long(data, 4, false);
    // Damage an offset, a byte count, the first LZW code, the IFD, and
    // selected field values without changing the surrounding file size.
    for at in [4, 8, directory, page.tags[324].at, page.tags[325].at, page.tags[256].at,
        page.tags[258].at, page.tags[259].at, page.tags[277].at, page.tags[284].at,
        page.tags[317].at, page.tags[322].at, page.tags[323].at] {
        bad[at] = 255;
        assert(!image.decode_render_tiff(bad));
        bad[at] = data[at];
    }
    assert(image.revision == revision && kgpui::image_revision(image.pixels) == revision);
    // Tag 274 is inline, big endian. Change orientation without copying
    // the tiled samples or altering the directory.
    bad[page.tags[274].at + 1] = 6;
    var rotated = kgpui::RenderImage { .. };
    assert(rotated.decode_image(bad) && rotated.width == 29 && rotated.height == 37);
    for y in 29 {
        for x in 37 {
            let src = 4 * (37 * y + x);
            let dest = 4 * (29 * x + 28 - y);
            assert(image.pixels[src..src + 4] == rotated.pixels[dest..dest + 4]);
        }
    }
    var unpacked: u8[5] = [0; 5];
    assert(kgpui::tiff_pack([128 as u8, 254, 7, 1, 8, 9], unpacked));
    assert(unpacked == [7 as u8, 7, 7, 8, 9]);
    assert(!kgpui::tiff_pack([251 as u8, 4], unpacked));
    assert(!kgpui::tiff_pack([4 as u8, 3], unpacked));
    print("TIFF planar tiles, predictor, rotation, short streams and atomicity passed");
}

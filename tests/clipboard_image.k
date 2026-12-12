import kgpui from "..";
import std;
fn main() {
    for kind in kgpui::CLIPBOARD_IMAGES {
        let value, valid = kgpui::clipboard_image_kind(kind.image_mime());
        assert(valid && value == kind && kind.image_extension().len > 0);
    }
    let a, ok = kgpui::clipboard_image_kind("image/jpg");
    let b, yes = kgpui::clipboard_image_kind("image/tif");
    let c, bad = kgpui::clipboard_image_kind("text/plain");
    assert(ok && yes && !bad && a == kgpui::ClipboardKind.Jpeg && b == kgpui::ClipboardKind.Tiff);
    var item = kgpui::ClipboardItem { .. };
    var img = kgpui::RenderImage { .. };
    assert(item.add_entry(kgpui::ClipboardKind.Text, "P1 1 1 0"));
    assert(item.add_entry(kgpui::ClipboardKind.Pnm, "P1 1 1 0"));
    assert(item.add_entry(kgpui::ClipboardKind.Png, "P1 1 1 0"));
    assert(item.add_entry(kgpui::ClipboardKind.Ico, embed_file("sizes.ico")));
    assert(item.add_entry(kgpui::ClipboardKind.Svg, "<svg><rect width='1' height='1' fill='red'/></svg>"));
    assert(!item.clipboard_image(0, img) && item.clipboard_image(1, img) && img.pixels[0] == 255);
    assert(!item.clipboard_image(2, img) && item.clipboard_image(3, img));
    assert(!item.clipboard_image(4, img) && item.clipboard_image(4, img, kgpui::ImageOptions { svg_width: 1, svg_height: 1, .. }));
    assert(!item.clipboard_image(-1, img) && !item.clipboard_image(5, img));
    print("Clipboard image types, aliases, typed decoders and SVG sizing passed");
}

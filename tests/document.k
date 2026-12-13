import kgpui from "..";
import std;
fn main() {
    var image: u8[>..<] = [];
    assert(kgpui::raster_svg(image, "<svg viewBox='0 0 4 4'><rect width='4' height='4' fill='red'/></svg>", 4, 4));
    var tags:  kgpui::SvgTag[>..<]  = [];
    var attrs: kgpui::SvgAttr[>..<] = [];
    assert(kgpui::svg_tokens("<svg><g transform='translate(1 2) scale(3)'><path d='M1 1'/></g></svg>", tags, attrs));
    let matrix, ok = kgpui::svg_transform(tags[1].attr(attrs, "transform"));
    assert(ok && matrix.e == 1 && matrix.a == 3);
    assert(kgpui::raster_svg(image, "<svg><g opacity='.5' transform='translate(1 0)' fill='currentColor'><rect width='2' height='2'/><rect x='1' width='2' height='2'/></g></svg>", 4, 2, kgpui::Color { 11, 22, 33 }));
    assert(image.len == 32 && image[3] == 0);
    for i in 1..4 { assert(image[i * 4] == 11 && image[i * 4 + 1] == 22 && image[i * 4 + 2] == 33 && image[i * 4 + 3] == 128); }
    assert(kgpui::raster_svg(image, "<svg><rect width='2' height='1' fill='url(#g)'/><defs><linearGradient id='g'><stop stop-color='red' offset='0'/><stop stop-color='#00f' offset='100%'/></linearGradient></defs></svg>", 2, 1));
    assert(image[0] == 191 && image[2] == 64 && image[4] == 64 && image[6] == 191);
    for xml in ["<svg><g></svg>", "<svg a='1' a='2'/>", "<!DOCTYPE svg><svg/>", "<svg><text>abc</text></svg>", "<svg><rect width='3' height='2' clip-path='url(#a)'/></svg>", "<svg><rect fill='url(#missing)'/></svg>", "<svg><image href='file'/></svg>", "<svg><path d='M1 0L'/></svg>"] {
        assert(!kgpui::raster_svg(image, xml, 4, 4));
        assert(image.len == 8 && image[0] == 191 && image[6] == 191);
    }
    // XML decl, comment, title text, comma-separated viewBox, rotate transform, polygon/polyline/line shapes.
    assert(kgpui::raster_svg(image, "<?xml version='1.0'?><!-- c --><svg viewBox='0,0,8,8'><title>icon</title><g transform='rotate(90 4 4)'><polygon points='1,1 7,1 4,7' fill='red'/><polyline points='1,1 7,7' fill='none' stroke='blue' stroke-width='1'/><line x1='0' y1='4' x2='8' y2='4' stroke='green' stroke-width='1'/></g></svg>", 8, 8));
    assert(image.len == 256);
    assert(!kgpui::raster_svg(image, "<!-- unterminated", 4, 4));
    assert(!kgpui::raster_svg(image, "<?xml unterminated", 4, 4));
}

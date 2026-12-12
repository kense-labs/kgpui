import kgpui from "..";
import std;
fn main() {
    channels();
    svg_alpha();
    let c = kgpui::rgba(0xff00cc88);
    assert(c.packed() == 0xff00cc88);
    assert(kgpui::hsla(1, 1, 0.5).to_rgb() == kgpui::rgb(0xff0000));
    assert(kgpui::red().to_rgb() == kgpui::rgb(0xff0000));
    var out: u8[>..] = [];
    c.write_hex(out);
    assert(out == "#ff00cc88");
    let q, ok = kgpui::parse_rgba("  #F0c8 ");
    assert(ok && q == c);
    print("Color packing passed");
}

fn svg_alpha() {
    var pixels: u8[>..<] = [];
    assert(kgpui::raster_svg(pixels, "<svg color='#a0b8'><rect width='1' height='1' fill='currentColor' fill-opacity='.5'/></svg>", 1, 1));
    assert(pixels[0] == 170 && pixels[2] == 187 && pixels[3] == 68);
    assert(kgpui::raster_svg(pixels, "<svg><linearGradient id='a'><stop stop-color='#ff000080' stop-opacity='.5'/></linearGradient><rect width='1' height='1' fill='url(#a)'/></svg>", 1, 1));
    assert(pixels[0] == 255 && pixels[3] == 64);
    for item in ["rgb(0 255 0 / 50%)", "rgba(0%,100%,0%,.5)", "hsl(-240deg 100% 50% / .5)", "hsla(120,100%,50%,.5)", "hsl(2.0943951rad 100% 50% / .5)", "hsl(.33333333turn 100% 50% / .5)", "hsl(133.33333grad 100% 50% / .5)"] {
        let color, ok = kgpui::functional_color(item);
        assert(ok && color.ink == kgpui::rgb(0x00ff00).ink && color.alpha == 0.5);
    }
    for item in ["rgb()", "rgb(1,2,3,)", "rgb(1 2,3)", "rgb(1% 2 / 4)", "rgb(1 2 3 /)", "hsl(3 22 3)", "rgba(1,2,3,4,5)", "rgb(1 2 3 / 0.5)x"] {
        let bad, accepted = kgpui::functional_color(item);
        assert(!accepted);
    }
}

fn channels() {
    for i in 256 {
        let value = i * 16777216 + (255 - i) * 65536 + 256 * i + i;
        let c = kgpui::rgba(value);
        assert(c.packed() == value && c.to_hsla().to_rgb() == c);
    }
    for bad in ["", "rgb", "fff", "#ff", "#00000", "#xyzz", "#00😊", "#00ff00g0", "#ffffffff0"] {
        let missing, valid = kgpui::parse_rgba(bad);
        assert(!valid);
    }
    let base = kgpui::black().with_alpha(0.4);
    let tint = base.blend(kgpui::white().opacity(0.5));
    assert(tint.l == 0.5 && tint.a == base.a);
    var color = kgpui::red().grayscale();
    color.fade_out(0.5);
    assert(color.s == 0 && color.l == 0.5 && color.a == 0.5);
    assert(kgpui::green().to_rgb() == kgpui::rgb(0x008000));
    assert(kgpui::yellow().to_rgb() == kgpui::rgb(0xffff00));
    assert(kgpui::blue().to_rgb() == kgpui::rgb(0x0000ff));
    let middle = kgpui::hsla(0.9, 1, 0.5).interpolate(kgpui::hsla(0.1, 1, 0.5), 0.5);
    assert(middle.to_rgb() == kgpui::red().to_rgb());
    assert(kgpui::rgb(0).interpolate(kgpui::rgb(0xffffff), 0.5) == kgpui::rgb(0x808080));
    let bg = kgpui::linear_gradient(0, kgpui::transparent_white().to_rgb(), kgpui::red().to_rgb());
    assert(!bg.is_transparent() && bg.opacity(0).is_transparent());
    var raw: u8[8] = [25, 50, 100, 128, 0, 0, 0, 0];
    assert(!kgpui::swap_rgba_pa_to_bgra(raw[..3]) && raw[0] == 25);
    assert(kgpui::swap_rgba_pa_to_bgra(raw) && raw[0] == 199 && raw[1] == 99 && raw[2] == 49 && raw[3] == 128 && raw[7] == 0);
}

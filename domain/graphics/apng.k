namespace kgpui;
import binary;
import math;
import std;

// PNG Third Edition, section 11.3.6. The container pass in read_png
// checks every chunk length and CRC, including ancillary animation data.
struct FrameControl {
    x: i64, y: i64, w: i64, h: i64, delay_us: i64, dispose: i64, over: bool, from_default: bool,
}
fn apng_control(data: const u8[:], info: PngInfo, first: bool) -> FrameControl, bool {
    var f = FrameControl { .. };
    if data.len != 26 || data[24] > 2 || data[25] > 1 { return f, false; }
    f.w = binary::u32be(data, 4);
    f.h = binary::u32be(data, 8);
    f.x = binary::u32be(data, 12);
    f.y = binary::u32be(data, 16);
    if f.w < 1 || f.h < 1 || f.x + f.w > info.w || f.y + f.h > info.h { return f, false; }
    if first && (f.w != info.w || f.h != info.h) { return f, false; }
    let num: i64 = binary::u16be(data, 20);
    let den: i64 = binary::u16be(data, 22);
    let divisor = if den == 0 { 100 } else { den };
    f.delay_us = if num == 0 { 1000 } else { (num * 1000000 + divisor / 2) / divisor };
    f.dispose = data[24];
    f.over = data[25] == 1;
    f.from_default = first;
    return f, true;
}
fn apng_blend(canvas: u8[:], at: i64, patch: const u8[:], src: i64, over: bool) {
    let a: i64 = patch[src + 3];
    if !over || a == 255 {
        for i in 4 { canvas[at + i] = patch[src + i]; }
        return;
    }
    if a == 0 { return; }
    let front = a * 255;
    let back = (255 - a) * canvas[at + 3];
    let alpha = front + back;
    for i in 3 {
        canvas[at + i] = ((front * patch[src + i] + back * canvas[at + i] + alpha / 2) / alpha) as u8;
    }
    canvas[at + 3] = ((alpha + 127) / 255) as u8;
}
fn apng_frame(image: RenderImage&, canvas: u8[:], f: FrameControl, patch: const u8[:]) {
    // Copy the preceding canvas first. PREVIOUS then needs no saved patch.
    let begin = image.pixels.len;
    image.pixels.append(canvas);
    for y in f.h {
        let row = 4 * ((y + f.y) * image.width + f.x);
        for x in f.w {
            let pos = row + 4 * x;
            apng_blend(image.pixels, begin + pos, patch, 4 * (y * f.w + x), f.over);
            if f.dispose == 0 {
                for i in 4 { canvas[pos + i] = image.pixels[begin + pos + i]; }
            } else if f.dispose == 1 {
                for i in 4 { canvas[pos + i] = 0; }
            }
        }
    }
    let prior = if image.frames.len == 0 { 0 } else { image.frames[image.frames.len - 1].end_us };
    image.frames.push(ImageFrame { prior + f.delay_us, image_revision(image.pixels[begin..]) });
}
fn decode_render_png(out: RenderImage&, data: const u8[:]) -> bool {
    var idat: u8[>..] = [];
    let info, ok = read_png(data, idat);
    if !ok { return false; }
    var fallback: u8[>..<] = [];
    let width, height, decoded = png_pixels(fallback, info, idat);
    if !decoded { return false; }
    var pending = RenderImage { width: width, height: height, .. };
    var canvas:     u8[>..<] = [];
    var patch:      u8[>..<] = [];
    var compressed: u8[>..]  = [];
    var count = 0;
    var next = 0;
    var started = false;
    var f = FrameControl { .. };
    var at = 8;
    while at < data.len {
        let n: i64 = binary::u32be(data, at);
        let tag = data[at + 4..at + 8];
        let payload = data[at + 8..at + 8 + n];
        at += n + 12;
        if tag == "acTL" {
            if started || count != 0 || n != 8 { return false; }
            count = binary::u32be(payload, 0);
            if count < 1 || count > 4096 || count * fallback.len > 134217728 { return false; }
            pending.plays = binary::u32be(payload, 4);
            if pending.plays > 2147483647 { return false; }
            canvas.resize(fallback.len, 0);
        } else if tag == "IDAT" { started = true; }
        else if tag == "fdAT" {
            if f.w == 0 || f.from_default || n < 4 || binary::u32be(payload, 0) != next { return false; }
            next++;
            compressed.append(payload[4..]);
        } else if tag == "fcTL" || tag == "IEND" {
            if f.w != 0 {
                if !started { return false; }
                if f.from_default { pending.apng_frame(canvas, f, fallback); }
                else {
                    var sub = info;
                    sub.w = f.w;
                    sub.h = f.h;
                    if compressed.len == 0 { return false; }
                    let w, h, valid = png_pixels(patch, sub, compressed);
                    if !valid { return false; }
                    pending.apng_frame(canvas, f, patch);
                    compressed.clear();
                }
            }
            if tag == "IEND" { break; }
            if pending.frames.len >= count || n != 26 || binary::u32be(payload, 0) != next { return false; }
            let control, valid = apng_control(payload, info, !started);
            if !valid { return false; }
            f = control;
            next++;
        }
    }
    if count == 0 { return out.set_rgba(width, height, fallback); }
    if pending.frames.len != count { return false; }
    out.width = width;
    out.height = height;
    out.plays = pending.plays;
    out.revision = image_revision(data);
    out.frames.clear();
    out.frames.append(pending.frames);
    out.pixels.clear();
    out.pixels.append(pending.pixels);
    true
}

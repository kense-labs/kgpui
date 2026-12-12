namespace kgpui;
import std;

struct FrameControl {
    x: i64, y: i64, w: i64, h: i64, delay_us: i64, dispose: i64, over: bool, from_default: bool,
}
fn blend_patch(canvas: u8[:], at: i64, patch: const u8[:], src: i64, over: bool) {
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
fn compose_frame(image: RenderImage&, canvas: u8[:], f: FrameControl, patch: const u8[:]) {
    // Copy the preceding canvas first. PREVIOUS then needs no saved patch.
    let begin = image.pixels.len;
    image.pixels.append(canvas);
    for y in f.h {
        let row = 4 * ((y + f.y) * image.width + f.x);
        for x in f.w {
            let pos = row + 4 * x;
            blend_patch(image.pixels, begin + pos, patch, 4 * (y * f.w + x), f.over);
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
fn publish_animation(out: RenderImage&, pending: RenderImage&, data: const u8[:]) -> bool {
    out.width = pending.width;
    out.height = pending.height;
    out.plays = pending.plays;
    out.revision = image_revision(data);
    out.frames.clear();
    out.frames.append(pending.frames);
    out.pixels.clear();
    out.pixels.append(pending.pixels);
    true
}
fn decode_image(image: RenderImage&, data: const u8[:]) -> bool {
    if data.len >= 6 && data[..3] == "GIF" { return image.decode_render_gif(data); }
    if data.len >= 2 && data[0] == 255 && data[1] == 216 { return image.decode_render_jpeg(data); }
    image.decode_render_png(data)
}

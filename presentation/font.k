namespace kgpui;
import math;

// Replace a single horizontal label without disturbing z-order or semantic bytes.
// The caller owns the image key and must change version when label inputs change.
fn rasterize_label(scene: Scene&, index: i64, face: TrueTypeFace, key: i64, version: i64, scale: i64 = 1, default_size: f32 = 14) -> bool {
    if index < 0 || index >= scene.commands.len || scale < 1 || scale > 8 || face.units <= 0 { return false; }
    let cmd = scene.commands[index];
    let r = cmd.rect;
    if !(r.w > 0 && r.h > 0 && r.w * scale <= 4096 && r.h * scale <= 4096 && cmd.clip.w > 0 && cmd.clip.h > 0) { return false; }
    var bitmap = StrokeMask { .. };
    match cmd.paint {
        Text t => {
            if t.rtl || t.start < 0 || t.length < 1 || t.length > 4096 || t.start > scene.bytes.len - t.length { return false; }
            let text = scene.bytes[t.start..t.start + t.length];
            if !valid_utf8(text) { return false; }
            let size = (if t.size > 0 { t.size } else { default_size }) * scale;
            if !(size > 0 && size <= 4096) { return false; }
            let unit = size / face.units;
            var ids: i64[>..<] = [];
            var at = 0;
            var width: f32 = 0;
            while at < text.len {
                let cp, n = utf8_decode(text, at);
                let id = face.glyph_id(cp);
                if id == 0 { return false; }
                ids.push(id);
                width += face.glyph_advance(id) * unit;
                at += n;
            }
            if t.ellipsis && width > r.w * scale { return false; }
            if !bitmap.reset(ceil(r.w * scale) as i64, ceil(r.h * scale) as i64) { return false; }
            var x: f32 = if t.left { 0.0 } else { (bitmap.width - width) / 2 };
            let baseline = (bitmap.height + (face.ascent + face.descent) * unit) / 2;
            var path = SvgPath { .. };
            for id in ids {
                if !face.glyph_path(id, Point { x, baseline }, size, path) { return false; }
                if path.starts.len > 0 && !bitmap.fill_svg(path) { return false; }
                x += face.glyph_advance(id) * unit;
            }
        },
        _ => { return false; },
    }
    bitmap.tint(cmd.ink);
    if !scene.image_rgba(cmd.clip, r, key, version, bitmap.width, bitmap.height, bitmap.rgba) { return false; }
    let image = scene.commands.pop();
    scene.commands[index] = image;
    true
}

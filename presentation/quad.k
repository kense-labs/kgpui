namespace kgpui;
import math;

fn quad_revision(p: QuadPlan) -> i64 {
    let b = p.brush;
    var h: i64 = match b.kind { Solid => 1, Linear => 2, Slash => 3, Checker => 4 };
    h = h * 2 + (if p.dashed { 1 } else { 0 });
    h = h * 2 + (if b.oklab { 1 } else { 0 });
    for v in [p.bounds.w, p.bounds.h, p.pixels.w, p.pixels.h, p.pixels.x - p.bounds.x, p.pixels.y - p.bounds.y,
        b.direction.x, b.direction.y, b.offset, b.width, b.gap] { h = raster_mix(h, v); }
    if b.kind == BackgroundKind.Linear {
        h = raster_mix(h, (p.pixels.x as i64) & 3);
        h = raster_mix(h, (p.pixels.y as i64) & 3);
    }
    for c in [b.first, b.last, p.border] {
        for v in [c.r, c.g, c.b, c.a] { h = raster_mix(h, v); }
    }
    for i in 4 {
        h = raster_mix(h, p.widths[i]);
        h = raster_mix(h, p.radii[i]);
    }
    h + 4503599627370496
}
fn quad_byte(value: f32) -> u8 { round(clamp(value, 0.0, 1.0) * 255) as u8 }
fn append_quad(scene: Scene&, p: QuadPlan, version: i64) {
    let w = p.pixels.w as i64;
    let h = p.pixels.h as i64;
    let start = scene.begin_raster(version, w * h * 4);
    if start < 0 { return; }
    let dx = p.pixels.x - p.bounds.x + 0.5;
    let dy = p.pixels.y - p.bounds.y + 0.5;
    if p.brush.kind == BackgroundKind.Solid {
        let has_b = p.border.a > 0;
        let top_pad = max(0.5, max(if has_b { p.widths[0] + 0.5 } else { 0.0 }, max(p.radii[0], p.radii[1])));
        let bot_pad = max(0.5, max(if has_b { p.widths[2] + 0.5 } else { 0.0 }, max(p.radii[2], p.radii[3])));
        let left_pad = max(0.5, max(if has_b { p.widths[3] + 0.5 } else { 0.0 }, max(p.radii[0], p.radii[3])));
        let right_pad = max(0.5, max(if has_b { p.widths[1] + 0.5 } else { 0.0 }, max(p.radii[1], p.radii[2])));
        let wf: f32 = w;
        let xi0 = clamp(ceil(left_pad - dx) + 1.0, 0.0, wf) as i64;
        let xi1 = clamp(floor(p.bounds.w - right_pad - dx), xi0, wf) as i64;
        let fill_ink = Color { quad_byte(p.brush.first.r), quad_byte(p.brush.first.g), quad_byte(p.brush.first.b) };
        let fill_alpha = quad_byte(p.brush.first.a);
        for y in h {
            let row_base = start + 4 * w * y;
            let py = dy + y;
            if xi0 < xi1 && py > top_pad && py < p.bounds.h - bot_pad {
                for x in 0..xi0 {
                    let c = p.quad_sample(dx + x, py);
                    scene.raster_pixel(row_base + 4 * x, Color { quad_byte(c.r), quad_byte(c.g), quad_byte(c.b) }, quad_byte(c.a));
                }
                if fill_alpha > 0 || has_b {
                    for x in xi0..xi1 { scene.raster_pixel(row_base + 4 * x, fill_ink, fill_alpha); }
                }
                for x in xi1..w {
                    let c = p.quad_sample(dx + x, py);
                    scene.raster_pixel(row_base + 4 * x, Color { quad_byte(c.r), quad_byte(c.g), quad_byte(c.b) }, quad_byte(c.a));
                }
                continue;
            }
            for x in w {
                let c = p.quad_sample(dx + x, py);
                scene.raster_pixel(row_base + 4 * x, Color { quad_byte(c.r), quad_byte(c.g), quad_byte(c.b) }, quad_byte(c.a));
            }
        }
        scene.finish_raster(version, start);
        return;
    }
    for y in h {
        for x in w {
            let c = p.quad_sample(dx + x, dy + y);
            let idx = start + 4 * (w * y + x);
            scene.raster_pixel(idx, Color { quad_byte(c.r), quad_byte(c.g), quad_byte(c.b) }, quad_byte(c.a));
        }
    }
    scene.finish_raster(version, start);
}
fn draw_rect_border(scene: Scene&, mask: Rect, p: QuadPlan, ink: Color, scale: f32) {
    let bx = p.bounds.x;
    let by = p.bounds.y;
    let bw = p.bounds.w;
    let bh = p.bounds.h;
    let t = min(bh, p.widths[0]);
    let r = min(bw, p.widths[1]);
    let b = min(max(0.0, bh - t), p.widths[2]);
    let l = min(bw, p.widths[3]);
    let alpha = p.border.a;
    let mid_y = by + t;
    let mid_h = max(0.0, bh - t - b);
    let r_adj = min(max(0.0, bw - l), r);
    for strip in [
        Rect { bx, by, bw, t },
        Rect { bx, by + bh - b, bw, b },
        Rect { bx, mid_y, l, mid_h },
        Rect { bx + bw - r_adj, mid_y, r_adj, mid_h },
    ] {
        if strip.w <= 0 || strip.h <= 0 { continue; }
        let clipped = intersection(mask, Rect { strip.x / scale, strip.y / scale, strip.w / scale, strip.h / scale });
        if clipped.w > 0 && clipped.h > 0 { scene.draw(clipped, clipped, ink, Paint.Fill { 0 }, alpha); }
    }
}
fn paint_quad(scene: Scene&, mask: Rect, q: PaintQuad, key: i64, scale: f32 = 1, opacity: f32 = 1) -> bool {
    if key <= 0 || key > 9007199254740991 { return false; }
    let p, ok = q.quad_plan(mask, scale, opacity);
    if !ok { return false; }
    let r = p.pixels;
    if r.w <= 0 || r.h <= 0 { return true; }
    let dest = Rect { r.x / scale, r.y / scale, r.w / scale, r.h / scale };
    if p.border.a == 0 && !p.rounded && p.brush.kind == BackgroundKind.Solid {
        if p.brush.first.a > 0 { scene.draw(dest, dest, q.background.first.ink, Paint.Fill { 0 }, p.brush.first.a); }
        return true;
    }
    if r.w > 8192 || r.h > 8192 || r.w * r.h > 4194304 {
        if !p.dashed && p.brush.kind == BackgroundKind.Solid {
            let uniform_r = p.radii[0] == p.radii[1] && p.radii[1] == p.radii[2] && p.radii[2] == p.radii[3];
            let uniform_w = p.widths[0] == p.widths[1] && p.widths[1] == p.widths[2] && p.widths[2] == p.widths[3];
            let has_fill = p.brush.first.a > 0;
            let has_border = p.border.a > 0 && (p.widths[0] > 0 || p.widths[1] > 0 || p.widths[2] > 0 || p.widths[3] > 0);
            if !p.rounded {
                if has_fill { scene.draw(dest, dest, q.background.first.ink, Paint.Fill { 0 }, p.brush.first.a); }
                if has_border { scene.draw_rect_border(dest, p, q.border.ink, scale); }
                return true;
            }
            if uniform_r && (!has_border || uniform_w) {
                let full = Rect { p.bounds.x / scale, p.bounds.y / scale, p.bounds.w / scale, p.bounds.h / scale };
                if has_fill { scene.draw(dest, full, q.background.first.ink, Paint.Fill { p.radii[0] / scale }, p.brush.first.a); }
                if has_border {
                    let bw = p.widths[0] / scale;
                    let half = bw / 2;
                    let inset = Rect { full.x + half, full.y + half, max(0.0, full.w - bw), max(0.0, full.h - bw) };
                    if inset.w > 0 && inset.h > 0 {
                        scene.draw(dest, inset, q.border.ink, Paint.Stroke { max(0.0, p.radii[0] / scale - half), bw }, p.border.a);
                    } else {
                        scene.draw(dest, full, q.border.ink, Paint.Fill { p.radii[0] / scale }, p.border.a);
                    }
                }
                return true;
            }
        }
        return false;
    }
    let w = r.w as i64;
    let h = r.h as i64;
    let version = p.quad_revision();
    var start = scene.bytes.len;
    block {
        let cached = scene.images.get(key);
        if cached {
            if cached.version != version || cached.width != w || cached.height != h { return false; }
            start = cached.start;
        }
    }
    if start == scene.bytes.len {
        scene.append_quad(p, version);
        let added = scene.images.insert(key, ImageRef { version, w, h, start });
    }
    scene.draw(dest, dest, gray(255), Paint.Image { key, version, w, h, start });
    true
}

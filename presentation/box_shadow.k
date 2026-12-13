namespace kgpui;
import math;
import std;

fn shadow_revision(p: ShadowPlan) -> i64 {
    var h: i64 = (p.ink.r as i64) * 65536 + (p.ink.g as i64) * 256 + p.ink.b;
    h = raster_mix(h, p.opacity);
    h = raster_mix(h, p.pixels.w);
    h = raster_mix(h, p.pixels.h);
    for i in 2 {
        if i == 1 && !p.inset { break; }
        let f = if i == 0 { p.shape } else { p.element };
        for v in [f.center.x - p.pixels.x, f.center.y - p.pixels.y, f.half.x, f.half.y, f.short_edge, f.inverse] {
            h = raster_mix(h, v);
        }
        for c in f.corners {
            h = raster_mix(h, c.radius);
            h = raster_mix(h, c.power);
            h = raster_mix(h, c.peak);
        }
    }
    h % 2251799813685248
}
fn clear_shadow_cache(scene: Scene&) { scene.clear_raster_cache(); }
fn fill_shadow_span(scene: Scene&, row_base: i64, x0: i64, x1: i64, ink: Color, alpha: u8) {
    if alpha == 0 { return; }
    for x in x0..x1 {
        scene.raster_pixel(row_base + 4 * x, ink, alpha);
    }
}
fn append_shadow(scene: Scene&, plan: ShadowPlan, version: i64) {
    let r = plan.pixels;
    let w = r.w as i64;
    let h = r.h as i64;
    let bytes = w * h * 4;
    let start = scene.begin_raster(version, bytes);
    if start < 0 { return; }
    let f = plan.shape;
    let use_spans = !plan.inset && f.short_edge > 0;
    for y in h {
        let row_base = start + 4 * w * y;
        let py = r.y + y + 0.5;
        if use_spans {
            let dy = py - f.center.y;
            let ady = abs(dy);
            let c_left = if dy < 0 { 0 } else { 3 };
            let c_right = if dy < 0 { 1 } else { 2 };
            let m_left = max(f.corners[c_left].radius, f.half.y - ady);
            let m_right = max(f.corners[c_right].radius, f.half.y - ady);
            let wf: f32 = w;
            var xl0 = clamp(ceil(f.center.x - (f.half.x - m_left) - r.x - 0.5) + 1.0, 0.0, wf) as i64;
            let xl1 = clamp(floor(f.center.x - r.x - 0.5), 0.0, wf) as i64;
            if xl0 > xl1 { xl0 = xl1; }
            let xr0 = clamp(ceil(f.center.x - r.x - 0.5) + 1.0, xl1, wf) as i64;
            let xr1 = clamp(floor(f.center.x + (f.half.x - m_right) - r.x - 0.5), xr0, wf) as i64;
            for x in 0..xl0 {
                let a = plan.shadow_alpha(r.x + x + 0.5, py);
                scene.raster_pixel(row_base + 4 * x, plan.ink, round(a * 255) as u8);
            }
            if xl0 < xl1 {
                let al = round(plan.shadow_alpha(r.x + xl0 + 0.5, py) * 255) as u8;
                scene.fill_shadow_span(row_base, xl0, xl1, plan.ink, al);
            }
            for x in xl1..xr0 {
                let a = plan.shadow_alpha(r.x + x + 0.5, py);
                scene.raster_pixel(row_base + 4 * x, plan.ink, round(a * 255) as u8);
            }
            if xr0 < xr1 {
                let ar = round(plan.shadow_alpha(r.x + xr0 + 0.5, py) * 255) as u8;
                scene.fill_shadow_span(row_base, xr0, xr1, plan.ink, ar);
            }
            for x in xr1..w {
                let a = plan.shadow_alpha(r.x + x + 0.5, py);
                scene.raster_pixel(row_base + 4 * x, plan.ink, round(a * 255) as u8);
            }
            continue;
        }
        for x in w {
            let idx = row_base + 4 * x;
            let a = plan.shadow_alpha(r.x + x + 0.5, py);
            scene.raster_pixel(idx, plan.ink, round(a * 255) as u8);
        }
    }
    scene.finish_raster(version, start);
}
struct ShadowDraw { key: i64, version: i64, start: i64, plan: ShadowPlan }
// Reserve one image key per input layer, including skipped layers. Check
// every draw in this pass before committing any commands or image bytes.
fn paint_shadow_layers(scene: Scene&, mask: Rect, box: Rect, radii: CornerRadii, layers: const BoxShadow[:], first_key: i64, inset: bool, scale: f32, opacity: f32, pixel_budget: i64 = 16777216) -> bool {
    if first_key <= 0 || layers.len > 9007199254740992 - first_key { return false; }
    var draws: ShadowDraw[>..<] = [];
    if pixel_budget < 0 { return false; }
    var remaining = min(pixel_budget, 16777216);
    for i in layers.len {
        if layers[i].inset != inset { continue; }
        let plan, valid = shadow_plan(mask, box, radii, layers[i], scale, opacity);
        if !valid { return false; }
        if plan.pixels.w <= 0 { continue; }
        let w = plan.pixels.w as i64;
        let h = plan.pixels.h as i64;
        let key = first_key + i;
        let version = plan.shadow_revision();
        var start = -1;
        let cached = scene.images.get(key);
        if cached {
            if cached.version != version || cached.width != w || cached.height != h { return false; }
            start = cached.start;
        } else {
            remaining -= w * h;
            if remaining < 0 { return false; }
        }
        draws.push(ShadowDraw { key, version, start, plan });
    }
    for d in draws {
        let p = d.plan;
        let r = p.pixels;
        let w = r.w as i64;
        let h = r.h as i64;
        let target = Rect { r.x / scale, r.y / scale, r.w / scale, r.h / scale };
        var start = d.start;
        if start < 0 {
            start = scene.bytes.len;
            scene.append_shadow(p, d.version);
            let added = scene.images.insert(d.key, ImageRef { d.version, w, h, start });
        }
        scene.draw(mask, target, gray(255), Paint.Image { d.key, d.version, w, h, start });
    }
    true
}
fn paint_drop_shadows(scene: Scene&, mask: Rect, box: Rect, radii: CornerRadii, layers: const BoxShadow[:], first_key: i64, scale: f32 = 1, opacity: f32 = 1) -> bool {
    scene.paint_shadow_layers(mask, box, radii, layers, first_key, false, scale, opacity)
}
fn paint_inset_shadows(scene: Scene&, mask: Rect, box: Rect, radii: CornerRadii, layers: const BoxShadow[:], first_key: i64, scale: f32 = 1, opacity: f32 = 1) -> bool {
    scene.paint_shadow_layers(mask, box, radii, layers, first_key, true, scale, opacity)
}

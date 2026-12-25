namespace desktop;
import gfx;
import ui;
import math;
import dictionary;

// Increment revision whenever the font bytes, variation coordinates or face order change.
struct Fonts {
    faces:        const kgpui::TrueTypeFace[:],
    revision:     i64,
    scale:        i64 = 1,
    default_size: f32 = 14,
    mono_faces:   const kgpui::TrueTypeFace[:],
}
struct Tile { page: i64, region: kgpui::Rect, offset: kgpui::Rect }
struct GlyphDraw { tile: Tile, x: i64, y: i64 }
struct GlyphStats { hits: i64, uploads: i64, bytes: i64, fallbacks: i64, recycled: i64, spills: i64, spill_bytes: i64 }
struct ShapedLabel {
    key:         u64,
    size:        f32,
    weight:      i64,
    limit:       f32,
    rtl:         bool,
    mono:        bool,
    width:       f32,
    ascent:      f32,
    descent:     f32,
    text_start:  i64,
    text_len:    i64,
    glyph_start: i64,
    glyph_len:   i64,
}
let ATLAS_SIDE = 512;
let LABEL_CACHE_MAX_SLOTS:  i64 = 1024;
let LABEL_CACHE_MAX_BYTES:  i64 = 131072;
let LABEL_CACHE_MAX_GLYPHS: i64 = 32768;

fn clear_page(images: Images&, page: i64) {
    var keys: i64[>..] = [];
    images.tiles.each() { key, value => if value.page == page { keys.push(key); } };
    for key in keys { let removed = images.tiles.remove(key); }
    let handle = images.sheets[page];
    if handle.id != 0 { gfx::release(handle); }
    images.sheets[page] = gfx::Texture { 0 };
    images.pages[page] = kgpui::AtlasPage { .. };
}
fn clear_fonts(images: Images&) {
    for i in images.pages.len { images.clear_page(i); }
    images.tiles.clear();
    images.label_slots.clear();
    images.label_map.clear();
    images.label_bytes.clear();
    images.label_glyphs.clear();
}
fn label_cache_hash(text: const u8[:], size_q: i64, weight: i64, limit_q: i64, rtl: bool, mono: bool) -> u64 {
    var h: u64 = 14695981039346656037;
    h = (h ^ (size_q as u64)) * 1099511628211;
    h = (h ^ (weight as u64)) * 1099511628211;
    h = (h ^ (limit_q as u64)) * 1099511628211;
    let flags: u64 = (if rtl { 1 } else { 0 }) | (if mono { 2 } else { 0 });
    h = (h ^ flags) * 1099511628211;
    for b in text { h = (h ^ b) * 1099511628211; }
    h
}
fn cache_glyph(images: Images&, face: kgpui::TrueTypeFace, id: i64, stamp: kgpui::GlyphStamp, scale: i64) -> Tile, bool {
    let empty = Tile { page: -1, .. };
    if stamp.key < 0 { return empty, false; }
    let hit = images.tiles.get(stamp.key);
    if hit {
        if hit.page >= 0 { images.pages[hit.page].used = images.frame; }
        images.glyphs.hits++;
        return hit, true;
    }
    var bitmap = kgpui::StrokeMask { .. };
    let offset, valid = face.glyph_mask(id, stamp, scale, ATLAS_SIDE, bitmap);
    if !valid { return empty, false; }
    // Zero-width glyphs (e.g. spaces) need no atlas pixels and must not
    // evict a live 512x512 texture sheet.
    if bitmap.width == 0 {
        let tile = Tile { -1, kgpui::Rect { 0, 0, 0, 0 }, offset };
        if images.tiles.count < 4096 { let added = images.tiles.insert(stamp.key, tile); }
        return tile, true;
    }
    let slot = kgpui::atlas_placement(images.pages, ATLAS_SIDE, bitmap.width, bitmap.height, images.frame);
    if slot.page < 0 { return empty, false; }
    if slot.recycle {
        images.clear_page(slot.page);
        images.glyphs.recycled++;
    }
    var handle = images.sheets[slot.page];
    if handle.id == 0 {
        handle = gfx::texture2d(ATLAS_SIDE, ATLAS_SIDE);
        if handle.id == 0 { return empty, false; }
        images.sheets[slot.page] = handle;
    }
    let region = gfx::Region { x: slot.x as i32, y: slot.y as i32, w: bitmap.width as i32, h: bitmap.height as i32, d: 1 };
    if !gfx::update_texture(handle, region, bitmap.rgba) { return empty, false; }
    images.glyphs.uploads++;
    images.glyphs.bytes += bitmap.rgba.len;
    let tile = Tile { slot.page, kgpui::Rect { slot.x, slot.y, bitmap.width, bitmap.height }, offset };
    images.pages[slot.page] = slot.next;
    let added = images.tiles.insert(stamp.key, tile);
    return tile, true;
}

// If every page is pinned, preserve K shaping in a temporary whole-label
// texture. Negative keys cannot collide with public scene image keys.
fn spill_label(images: Images&, ctx: ui::Context, c: kgpui::Command, faces: const kgpui::TrueTypeFace[:], scale: i64, layout: kgpui::LabelLayout&, size: f32, left: bool, right: bool) -> bool {
    let r = c.rect;
    let pixels = ceil(r.w * scale) * ceil(r.h * scale);
    if !(pixels > 0 && images.glyphs.spill_bytes + pixels * 4 <= 16777216) { return false; }
    var mask = kgpui::StrokeMask { .. };
    if !mask.label_mask(layout, faces, size, r, scale, left, right) { return false; }
    mask.tint(kgpui::gray(255));
    let handle = images.retain(-1 - images.glyphs.spills, images.frame, mask.width, mask.height, mask.rgba);
    if handle.id == 0 { return false; }
    images.glyphs.spills++;
    images.glyphs.spill_bytes += mask.rgba.len;
    ui::draw_image(ctx, box(r), ui::texture_image(handle), color(c.ink, c.opacity));
    true
}

// Queue only after the entire label has resolved. A missing glyph or full
// atlas leaves no partial draws in the host command stream.
fn draw_label(images: Images&, ctx: ui::Context, c: kgpui::Command, text: const u8[:], fonts: Fonts) -> bool {
    let r = c.rect;
    let scale = fonts.scale;
    if scale < 1 || scale > 8 || !(r.w > 0 && r.h > 0) { return false; }
    let clip = kgpui::intersection(c.clip, r);
    if clip.w <= 0 || clip.h <= 0 { return true; }
    var draws: GlyphDraw[>..] = [];
    match c.paint {
        Text t => {
            let use_mono = t.mono && fonts.mono_faces.len > 0;
            let active_faces = if use_mono { fonts.mono_faces } else { fonts.faces };
            let face_bias: i64 = if use_mono { 32 } else { 0 };
            let size = (if t.size > 0 { t.size } else { fonts.default_size }) * scale;
            let limit: f32 = if t.ellipsis { r.w * scale } else { -1.0 };
            let size_q = floor(size * 64 + 0.5) as i64;
            let limit_q = if limit >= 0 { floor(limit * 4 + 0.5) as i64 } else { -1 };
            let h = label_cache_hash(text, size_q, t.weight, limit_q, t.rtl, use_mono);
            var hit_idx: i64 = -1;
            block {
                let found = images.label_map.get(h);
                if found {
                    let idx: i64 = found;
                    if idx >= 0 && idx < images.label_slots.len {
                        let slot = images.label_slots[idx];
                        if slot.key == h && slot.size == size && slot.weight == t.weight && slot.limit == limit &&
                           slot.rtl == t.rtl && slot.mono == use_mono && slot.text_len == text.len &&
                           images.label_bytes[slot.text_start..slot.text_start + slot.text_len] == text {
                            hit_idx = idx;
                        }
                    }
                }
            }
            if hit_idx >= 0 {
                let slot = images.label_slots[hit_idx];
                let x = r.x * scale + kgpui::label_offset(r.w * scale - slot.width, t.left, t.right);
                let y = r.y * scale + (r.h * scale + slot.ascent + slot.descent) / 2;
                for gi in slot.glyph_start..slot.glyph_start + slot.glyph_len {
                    let glyph = images.label_glyphs[gi];
                    var sg = glyph;
                    if face_bias > 0 && sg.face >= 0 && sg.face < 32 { sg.face += face_bias; }
                    let origin = kgpui::Point { x + glyph.x, y + glyph.y };
                    let stamp = kgpui::glyph_stamp(sg, origin, size, scale);
                    let tile, ready = images.cache_glyph(active_faces[glyph.face], glyph.id, stamp, scale);
                    if !ready {
                        var fb_layout = kgpui::LabelLayout { width: slot.width, ascent: slot.ascent, descent: slot.descent, .. };
                        fb_layout.glyphs.append(images.label_glyphs[slot.glyph_start..slot.glyph_start + slot.glyph_len]);
                        return images.spill_label(ctx, c, active_faces, scale, fb_layout, size, t.left, t.right);
                    }
                    if tile.region.w > 0 { draws.push(GlyphDraw { tile, stamp.x, stamp.y }); }
                }
            } else {
                var layout = kgpui::LabelLayout { .. };
                if !layout.layout_weighted(active_faces, text, size, t.weight, limit, if t.rtl { kgpui::Direction.Rtl } else { kgpui::Direction.Ltr }) { return false; }
                if text.len <= 512 && layout.glyphs.len <= 512 {
                    if images.label_slots.len >= LABEL_CACHE_MAX_SLOTS ||
                       images.label_bytes.len + text.len > LABEL_CACHE_MAX_BYTES ||
                       images.label_glyphs.len + layout.glyphs.len > LABEL_CACHE_MAX_GLYPHS {
                        images.label_slots.clear();
                        images.label_map.clear();
                        images.label_bytes.clear();
                        images.label_glyphs.clear();
                    }
                    let ts = images.label_bytes.len;
                    images.label_bytes.append(text);
                    let gs = images.label_glyphs.len;
                    images.label_glyphs.append(layout.glyphs);
                    let slot_idx = images.label_slots.len;
                    images.label_slots.push(ShapedLabel {
                        h, size, t.weight, limit, t.rtl, use_mono,
                        layout.width, layout.ascent, layout.descent,
                        ts, text.len, gs, layout.glyphs.len,
                    });
                    let _ = images.label_map.insert(h, slot_idx);
                }
                let x = r.x * scale + kgpui::label_offset(r.w * scale - layout.width, t.left, t.right);
                let y = r.y * scale + (r.h * scale + layout.ascent + layout.descent) / 2;
                for glyph in layout.glyphs {
                    var sg = glyph;
                    if face_bias > 0 && sg.face >= 0 && sg.face < 32 { sg.face += face_bias; }
                    let origin = kgpui::Point { x + glyph.x, y + glyph.y };
                    let stamp = kgpui::glyph_stamp(sg, origin, size, scale);
                    let tile, ready = images.cache_glyph(active_faces[glyph.face], glyph.id, stamp, scale);
                    if !ready { return images.spill_label(ctx, c, active_faces, scale, layout, size, t.left, t.right); }
                    if tile.region.w > 0 { draws.push(GlyphDraw { tile, stamp.x, stamp.y }); }
                }
            }
        },
        _ => { return false; },
    }
    ui::push_scissor(ctx, box(clip));
    for draw in draws {
        let tile = draw.tile;
        let handle = images.sheets[tile.page];
        let image = ui::subimage_id(handle.id, ATLAS_SIDE, ATLAS_SIDE, box(tile.region));
        let p = tile.offset;
        ui::draw_image(ctx, ui::rect(draw.x + p.x, draw.y + p.y, p.w, p.h), image, color(c.ink, c.opacity));
    }
    true
}

namespace kgpui;
import math;
import std;

// Glyph positions are relative to the left baseline, in device pixels.
// Byte ranges and caret stops always refer to the original UTF-8 input.
struct LabelGlyph {
    face: i64, id: i64, start: i64, end: i64, x: f32, y: f32, advance: f32,
}
struct LabelStop { offset: i64, x: f32 }
root struct LabelLayout {
    glyphs: LabelGlyph[>..<], stops: LabelStop[>..<],
    width:  f32, ascent: f32, descent: f32, visible: i64, truncated: bool,
}

fn covering_face(faces: const TrueTypeFace[:], cluster: const u8[:]) -> i64 {
    for i in faces.len {
        var at = 0;
        while at < cluster.len {
            let cp, n = utf8_decode(cluster, at);
            if faces[i].glyph_id(cp) == 0 { break; }
            at += n;
        }
        if at == cluster.len { return i; }
    }
    -1
}
fn append_label_run(layout: LabelLayout&, face: TrueTypeFace, index: i64, size: f32, text: const u8[:], base: i64) -> bool {
    var run = GlyphRun { .. };
    if !face.shape_latin(text, run) { return false; }
    let unit = size / face.units;
    layout.ascent = max(layout.ascent, face.ascent * unit);
    layout.descent = min(layout.descent, face.descent * unit);
    let x = layout.width;
    var pen = 0;
    for g in run.glyphs {
        layout.glyphs.push(LabelGlyph { index, g.id, base + g.start, base + g.end,
            x + (pen + g.dx) * unit, -g.dy * unit, g.advance * unit });
        pen += g.advance;
    }
    layout.width = x + pen * unit;
    true
}
// Coalesce adjacent graphemes before substitution so ligatures and pair
// positioning survive. Never combine glyphs across a change of face.
fn compose_label(layout: LabelLayout&, faces: const TrueTypeFace[:], text: const u8[:], size: f32) -> bool {
    layout.glyphs.clear();
    layout.stops.clear();
    layout.width = 0;
    layout.ascent = 0;
    layout.descent = 0;
    layout.truncated = false;
    layout.visible = text.len;
    var first = 0;
    var selected = -1;
    var at = 0;
    while at < text.len {
        let end = next_grapheme(text, at);
        let index = covering_face(faces, text[at..end]);
        if index < 0 { return false; }
        if index != selected {
            if selected >= 0 && !layout.append_label_run(faces[selected], selected, size, text[first..at], first) { return false; }
            first = at;
            selected = index;
        }
        at = end;
    }
    if selected >= 0 && !layout.append_label_run(faces[selected], selected, size, text[first..], first) { return false; }
    true
}
// A combining sequence has only outer stops. In a ligature spanning several
// graphemes, divide the advance evenly in the absence of font caret data.
fn label_stops(layout: LabelLayout&, edges: const i64[:]) {
    layout.stops.push(LabelStop { 0, 0 });
    var next = 1;
    var x: f32 = 0;
    for g in layout.glyphs {
        if g.start >= layout.visible { break; }
        let first = next;
        while next < edges.len && edges[next] <= g.end && edges[next] <= layout.visible { next++; }
        let count = next - first;
        for j in count {
            layout.stops.push(LabelStop { edges[first + j], x + g.advance * (j + 1) / count });
        }
        x += g.advance;
    }
    if !layout.truncated && layout.stops.len > 1 { layout.stops[layout.stops.len - 1].x = layout.width; }
}
fn fit_prefix(layout: LabelLayout&, faces: const TrueTypeFace[:], text: const u8[:], size: f32, cut: i64) -> bool {
    let face = covering_face(faces, "…");
    if face < 0 || !layout.compose_label(faces, text[..cut], size) { return false; }
    // Keep the synthetic suffix separate from the last source cluster.
    if !layout.append_label_run(faces[face], face, size, "…", cut) { return false; }
    layout.truncated = true;
    layout.glyphs[layout.glyphs.len - 1].end = text.len;
    true
}
// A negative limit disables ellipsis. Keep the previous layout on failure.
fn layout_label(out: LabelLayout&, faces: const TrueTypeFace[:], text: const u8[:], size: f32, limit: f32 = -1) -> bool {
    if faces.len == 0 || faces.len > 64 || text.len > 4096 || !valid_utf8(text) ||
        !(size > 0 && size <= 4096) || !is_finite(limit) { return false; }
    for face in faces { if face.units <= 0 { return false; } }
    var edges: i64[>..<] = [];
    edges.push(0);
    var at = 0;
    while at < text.len {
        at = next_grapheme(text, at);
        edges.push(at);
    }
    var layout = LabelLayout { .. };
    if !layout.compose_label(faces, text, size) { return false; }
    if limit >= 0 && layout.width > limit {
        if !layout.fit_prefix(faces, text, size, 0) || layout.width > limit { return false; }
        var lo = 0;
        var hi = edges.len - 1;
        while lo + 1 < hi {
            let mid = (lo + hi) / 2;
            if !layout.fit_prefix(faces, text, size, edges[mid]) { return false; }
            if layout.width <= limit { lo = mid; } else { hi = mid; }
        }
        if layout.visible != edges[lo] && !layout.fit_prefix(faces, text, size, edges[lo]) { return false; }
    }
    layout.label_stops(edges);
    out.glyphs.clear();
    out.glyphs.append(layout.glyphs);
    out.stops.clear();
    out.stops.append(layout.stops);
    out.width = layout.width;
    out.ascent = layout.ascent;
    out.descent = layout.descent;
    out.visible = layout.visible;
    out.truncated = layout.truncated;
    true
}
fn label_hit(layout: LabelLayout&, x: f32) -> i64 {
    if layout.stops.len == 0 || !is_finite(x) { return 0; }
    var nearest = 0;
    for i in 1..layout.stops.len {
        if abs(layout.stops[i].x - x) <= abs(layout.stops[nearest].x - x) { nearest = i; }
    }
    layout.stops[nearest].offset
}

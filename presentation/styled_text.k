namespace kgpui;
import std;
import math;

fn styled_text(ui: Elements&, index: i64, highlights: const TextHighlight[:]) -> bool {
    if !ui.writable_record(index) { return false; }
    let record = ui.records[index];
    let text = ui.bytes[record.text..record.name];
    if !valid_highlights(text, highlights) {
        ui.failed = true;
        return false;
    }
    ui.records[index].highlight_start = ui.highlights.len;
    ui.records[index].highlight_count = highlights.len;
    ui.highlights.append(highlights);
    true
}

fn grapheme_natural_width(text: const u8[:], pos: i64, font_size: f32) -> f32 {
    let cp, step = utf8_decode(text, pos);
    if step <= 0 { return font_size * 0.6; }
    // CJK, Hangul, fullwidth, and emoji scalars occupy ~1em; narrow scripts ~0.6em.
    if (cp >= 0x1100 && cp <= 0x11ff) || (cp >= 0x2e80 && cp <= 0xa4cf) ||
        (cp >= 0xac00 && cp <= 0xd7af) || (cp >= 0xf900 && cp <= 0xfaff) ||
        (cp >= 0xff01 && cp <= 0xff60) || cp >= 0x1f000 {
        return font_size;
    }
    font_size * 0.6
}

fn offset_at_or_after(offsets: const i64[:], value: i64) -> i64 {
    var lo = 0;
    var hi = offsets.len;
    while lo < hi {
        let mid = lo + (hi - lo) / 2;
        if offsets[mid] < value { lo = mid + 1; } else { hi = mid; }
    }
    lo
}

// Compute run advances within a line span [span_start, span_end) using measured
// ClusterMetric widths when available, or font-scaled natural widths (never
// stretching text across an oversized container).
fn styled_span_widths(
    text:       const u8[:],
    runs:       const StyledRun[:],
    span_start: i64,
    span_end:   i64,
    metrics:    const ClusterMetric[:],
    offsets:    const i64[:],
    font_size:  f32,
    box_w:      f32,
    widths:     f32[>..<]&,
) {
    widths.clear();
    if text.len == 0 || runs.len == 0 || span_end <= span_start { return; }
    let fs = if font_size > 0 { font_size } else { 14.0 };
    let has_metrics = metrics.len > 0 && offsets.len == metrics.len;
    var ci = if has_metrics { offset_at_or_after(offsets, span_start) } else { 0 };
    var raw:   f32[>..<] = [];
    var total: f32       = 0;
    for r in runs {
        let a = max(r.start, span_start);
        let b = min(r.end, span_end);
        var w: f32 = 0;
        if b > a {
            if has_metrics {
                while ci < metrics.len && offsets[ci] < a { ci++; }
                while ci < metrics.len && offsets[ci] < b {
                    w += max(0.0, metrics[ci].width);
                    ci++;
                }
            } else {
                var pos = a;
                while pos < b {
                    w += grapheme_natural_width(text, pos, fs);
                    pos = next_grapheme(text, pos);
                }
            }
        }
        raw.push(w);
        total += w;
    }
    let scale = if total > box_w && total > 0 && box_w > 0 { box_w / total } else { 1.0 };
    for w in raw { widths.push(w * scale); }
}

fn paint_styled_text(ui: Elements&, record: ElementRecord, scene: Scene&, mask: Rect, box: Rect, rtl: bool) {
    let e = record.element;
    let text = ui.bytes[record.text..record.name];
    let hl = ui.highlights[record.highlight_start..record.highlight_start + record.highlight_count];
    var runs: StyledRun[>..<] = [];
    if !resolve_styled_runs(text, hl, runs) || runs.len == 0 { return; }
    let clip = intersection(mask, box);
    if clip.w <= 0 || clip.h <= 0 { return; }
    let p = record.paragraph;
    let metrics = ui.metrics[p.start..p.start + p.count];
    let offsets = ui.offsets[p.start..p.start + p.count];
    let rows = if p.count > 0 {
        p.wrapped_lines(ui.metrics, box.w)
    } else {
        let n = label_rows(text);
        if e.max_lines > 0 { min(e.max_lines, n) } else { n }
    };
    if rows <= 0 { return; }
    let height = if e.leading > 0 { e.leading } else if p.height > 0 { p.height } else { box.h / rows };
    let top = box.y + (box.h - height * rows) / 2;
    var cursor = RowCursor { .. };
    var offset = 0;
    var widths: f32[>..<] = [];
    for row in rows {
        let span = if p.count > 0 {
            cursor.next_label_row(metrics, offsets, text.len, box.w)
        } else {
            let end, next = label_row(text, offset);
            let start = offset;
            offset = next;
            LabelRange { start, end, next <= text.len }
        };
        if span.end <= span.start { continue; }
        let row_y = top + height * row;
        if row_y + height <= clip.y { continue; }
        if row_y >= clip.y + clip.h { break; }
        styled_span_widths(text, runs, span.start, span.end, metrics, offsets, e.font_size, box.w, widths);
        var x = box.x;
        for i in runs.len {
            let r = runs[i];
            let a = max(r.start, span.start);
            let b = min(r.end, span.end);
            let w = widths[i];
            if b <= a || w <= 0 { continue; }
            let span_rect = Rect { x, row_y, w, height };
            if r.style.has_background && r.style.bg_alpha > 0 {
                // paint_elements_with multiplies all emitted commands by e.alpha.
                scene.draw(clip, span_rect, r.style.background, Paint.Fill { 2 }, r.style.bg_alpha);
            }
            let ink = if r.style.has_color { r.style.color } else { e.ink };
            let weight = if r.style.weight > 0 { r.style.weight } else { e.weight };
            scene.label(clip, span_rect, ink, text[a..b], e.font_size, true, false, rtl, weight, false, r.style.mono || e.mono);
            if scene.commands.len > 0 { scene.commands[scene.commands.len - 1].opacity = e.ink_alpha; }
            if (r.style.underline || e.has_underline) && height >= 2 {
                scene.draw(clip, Rect { x, row_y + height - 2, w, 1 }, ink, Paint.Fill { 0 }, e.ink_alpha);
            }
            if (r.style.strikethrough || e.has_line_through) && height >= 2 {
                scene.draw(clip, Rect { x, row_y + height / 2, w, 1 }, ink, Paint.Fill { 0 }, e.ink_alpha);
            }
            x += w;
        }
    }
}

fn hit_interactive_text(ui: Elements&, tree: Tree&, element_id: i64, point: Point) -> i64 {
    let found = tree.ids.get(element_id);
    guard found else { return 0; }
    let idx: i64 = found;
    if idx < 0 || idx >= ui.records.len || idx >= tree.nodes.len { return 0; }
    let n = tree.nodes[idx];
    if !n.active || n.hidden || n.invisible { return 0; }
    let visible = intersection(n.mask, n.bounds);
    if !inside(visible, point.x, point.y) { return 0; }
    let record = ui.records[idx];
    if record.highlight_count <= 0 { return 0; }
    let box = n.style.content_box(n.bounds);
    if !inside(box, point.x, point.y) { return 0; }
    let e = record.element;
    let text = ui.bytes[record.text..record.name];
    let hl = ui.highlights[record.highlight_start..record.highlight_start + record.highlight_count];
    var runs: StyledRun[>..<] = [];
    if !resolve_styled_runs(text, hl, runs) { return 0; }
    let p = record.paragraph;
    let metrics = ui.metrics[p.start..p.start + p.count];
    let offsets = ui.offsets[p.start..p.start + p.count];
    let rows = if p.count > 0 {
        p.wrapped_lines(ui.metrics, box.w)
    } else {
        let count = label_rows(text);
        if e.max_lines > 0 { min(e.max_lines, count) } else { count }
    };
    if rows <= 0 { return 0; }
    let height = if e.leading > 0 { e.leading } else if p.height > 0 { p.height } else { box.h / rows };
    let top = box.y + (box.h - height * rows) / 2;
    var cursor = RowCursor { .. };
    var offset = 0;
    var widths: f32[>..<] = [];
    for row in rows {
        let span = if p.count > 0 {
            cursor.next_label_row(metrics, offsets, text.len, box.w)
        } else {
            let end, next = label_row(text, offset);
            let start = offset;
            offset = next;
            LabelRange { start, end, next <= text.len }
        };
        let row_y = top + height * row;
        if point.y < row_y || point.y >= row_y + height || span.end <= span.start { continue; }
        styled_span_widths(text, runs, span.start, span.end, metrics, offsets, e.font_size, box.w, widths);
        return hit_styled_tag(runs, widths, box.x, point.x);
    }
    0
}

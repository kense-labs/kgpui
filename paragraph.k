namespace kgpui;
import std;
import math;
import linebreak;

fn hard_break(e: Editor&, i: i64) -> bool {
    let cp, size = utf8_decode(e.text, e.boundaries[i]);
    (cp >= 10 && cp <= 13) || cp == 0x85 || cp == 0x2028 || cp == 0x2029
}
// The host supplies a pair of visual edges per grapheme. Keep only the
// advance and break opportunities so layout never retains editor storage.
struct ClusterMetric { width: f32, hard: bool, soft: bool }
struct ParagraphMeasure { start: i64, count: i64, capacity: i64, minimum: f32, height: f32, revision: i64, fitted_width: f32, fitted_lines: i64 }
struct RowCursor { start: i64, index: i64, split: i64, x: f32 }

fn cluster_metric(e: Editor&, edges: const f32[:], i: i64) -> ClusterMetric {
    let soft = edges.len > 0 && e.breaks[e.boundaries[i + 1]] != 0;
    let width = if edges.len == 0 { 0.0 } else { abs(edges[2 * i + 1] - edges[2 * i]) };
    ClusterMetric { width, e.hard_break(i), soft }
}

// Return the end of a completed line, or -1 when the line continues.
// A soft break replays only the portion following the last separator.
fn advance_row(cursor: RowCursor&, metric: ClusterMetric, wrap: f32) -> i64 {
    let i = cursor.index;
    if metric.hard {
        cursor = RowCursor { i + 1, i + 1, i + 1, 0 };
        return i;
    }
    if wrap >= 0 && i > cursor.start && cursor.x + metric.width > wrap {
        let stop = if cursor.split > cursor.start { cursor.split } else { i };
        cursor = RowCursor { stop, stop, stop, 0 };
        return stop;
    }
    cursor.x += metric.width;
    cursor.index++;
    if metric.soft { cursor.split = cursor.index; }
    -1
}
fn wrapped_height(p: ParagraphMeasure, metrics: const ClusterMetric[:], width: f32) -> f32 {
    if p.fitted_lines > 0 && width == p.fitted_width { return p.fitted_lines * p.height; }
    var cursor = RowCursor { .. };
    var lines = 1;
    while cursor.index < p.count {
        let metric = metrics[p.start + cursor.index];
        if cursor.advance_row(metric, width) >= 0 { lines++; }
    }
    lines * p.height
}

// Repeated edits reuse the node's metric storage until a rebuild replaces it.
fn clear_paragraph(tree: Tree&, index: i64) -> bool {
    if index < 0 || index >= tree.nodes.len || tree.nodes[index].paragraph.height == 0 { return false; }
    tree.nodes[index].paragraph.height = 0;
    tree.nodes[index].paragraph.count = 0;
    tree.nodes[index].content = Size { .. };
    true
}

fn measure_paragraph(tree: Tree&, index: i64, e: Editor&, edges: const f32[:], height: f32) -> bool {
    let n = e.boundaries.len - 1;
    if index < 0 || index >= tree.nodes.len || tree.nodes[index].tail >= 0 ||
        n < 0 || edges.len != 2 * n || height <= 0 || !is_finite(height * (n + 1)) { return false; }
    for v in edges { if !is_finite(v) || v < 0 { return false; } }
    if e.breaks.len == 0 { line_breaks(e.text, e.breaks); }
    var maximum: f32 = 0;
    var minimum: f32 = 0;
    var line:    f32 = 0;
    var word:    f32 = 0;
    var lines = 1;
    for i in n {
        let m = e.cluster_metric(edges, i);
        if m.hard { lines++; line = 0; word = 0; continue; }
        line += m.width;
        if !is_finite(line) { return false; }
        word += m.width;
        maximum = max(maximum, line);
        minimum = max(minimum, word);
        if m.soft { word = 0; }
    }
    var p = tree.nodes[index].paragraph;
    if n > p.capacity {
        p.start = tree.clusters.len;
        p.capacity = max(n, p.capacity * 2);
        tree.clusters.resize(p.start + p.capacity, ClusterMetric { .. });
    }
    for i in n { tree.clusters[p.start + i] = e.cluster_metric(edges, i); }
    p.count = n;
    p.revision = e.revision;
    p.fitted_lines = 0;
    p.height = height;
    p.minimum = minimum;
    tree.nodes[index].paragraph = p;
    tree.nodes[index].content = Size { maximum, lines * height };
    true
}

// Measure paragraphs first, choose breaks in K, then shape each resulting
// row independently so that joining and bidi order follow actual line ends.
fn plan_rows(e: Editor&, edges: const f32[:], wrap: f32, rows: TextLine[>..<]&) -> bool {
    let n = e.boundaries.len - 1;
    if n < 0 || !is_finite(wrap) || wrap < 0 || (wrap > 0 && edges.len != 2 * n) { return false; }
    for v in edges { if !is_finite(v) || v < 0 { return false; } }
    if wrap > 0 && e.breaks.len == 0 { line_breaks(e.text, e.breaks); }
    rows.clear();
    var cursor = RowCursor { .. };
    let source = if wrap > 0 { edges } else { edges[0..0] };
    let limit = if wrap > 0 { wrap } else { -1.0 };
    while cursor.index < n {
        let start = cursor.start;
        let m = e.cluster_metric(source, cursor.index);
        let end = cursor.advance_row(m, limit);
        if end >= 0 { rows.push(TextLine { start, end, 0 }); }
    }
    rows.push(TextLine { cursor.start, n, 0 });
    true
}
fn valid_rows(e: Editor&, rows: const TextLine[:], edges: const f32[:]) -> bool {
    let n = e.boundaries.len - 1;
    if rows.len == 0 || n < 0 || edges.len != 2 * n { return false; }
    for v in edges { if !is_finite(v) || v < 0 { return false; } }
    var next = 0;
    for j in rows.len {
        let row = rows[j];
        if row.start != next || row.end < next || row.end > n { return false; }
        for i in next..row.end { if e.hard_break(i) { return false; } }
        next = row.end;
        if next < n && e.hard_break(next) { next++; }
        else if j + 1 < rows.len && (row.start == row.end || next == n) { return false; }
    }
    if rows[rows.len - 1].end != n { return false; }
    true
}
// The first overflowing row must shrink even when glyph offsets extend
// farther than the sum of advances. Prefer a legal break to an emergency one.
fn shorter_end(start: i64, end: i64, fit: i64, split: i64) -> i64 {
    if split > start && split < end && split <= fit { return split; }
    if fit > start && fit < end { return fit; }
    start + 1
}
fn overflow_end(e: Editor&, row: TextLine, edges: const f32[:], wrap: f32) -> i64 {
    if row.end - row.start < 2 { return row.end; }
    var actual: f32 = 0;
    for i in row.start..row.end {
        actual = max(actual, max(edges[2 * i], edges[2 * i + 1]));
    }
    if actual <= wrap { return row.end; }
    var width: f32 = 0;
    var fit = row.start;
    var split = row.start;
    for i in row.start..row.end - 1 {
        let m = e.cluster_metric(edges, i);
        width += m.width;
        if width > wrap { break; }
        fit = i + 1;
        if m.soft { split = fit; }
    }
    shorter_end(row.start, row.end, fit, split)
}

// Accept a complete set of row-local measurements. Return -1 for invalid
// input, zero for a stable plan, or one to ask the host to reshape. Within
// each hard paragraph keep the fitting prefix and repack the displaced tail.
fn refine_rows(e: Editor&, edges: const f32[:], wrap: f32, rows: TextLine[>..<]&) -> i64 {
    if wrap < 0 || !is_finite(wrap) || !e.valid_rows(rows, edges) { return -1; }
    if wrap == 0 { return 0; }
    if e.breaks.len == 0 { line_breaks(e.text, e.breaks); }
    var next: TextLine[>..<] = [];
    var keep = 0;
    var j = 0;
    while j < rows.len {
        let row = rows[j];
        let stop = e.overflow_end(row, edges, wrap);
        if stop == row.end { j++; continue; }
        next.append(rows[keep..j]);
        next.push(TextLine { row.start, stop, 0 });
        while j + 1 < rows.len && rows[j].end == rows[j + 1].start { j++; }
        let last = rows[j].end;
        var cursor = RowCursor { stop, stop, stop, 0 };
        while cursor.index < last {
            let start = cursor.start;
            let m = e.cluster_metric(edges, cursor.index);
            let end = cursor.advance_row(m, wrap);
            if end >= 0 { next.push(TextLine { start, end, 0 }); }
        }
        next.push(TextLine { cursor.start, last, 0 });
        j++;
        keep = j;
    }
    if keep == 0 { return 0; }
    next.append(rows[keep..rows.len]);
    rows.clear();
    rows.append(next);
    1
}
fn shape_rows(t: TextLayout&, e: Editor&, rows: const TextLine[:], edges: const f32[:], height: f32, wrap: f32 = 0) -> bool {
    if wrap < 0 || !is_finite(wrap) || height <= 0 || !is_finite(height) || !e.valid_rows(rows, edges) { return false; }
    t.wrap = wrap;
    t.runs.clear();
    t.measured_cells = false;
    t.rtl.clear();
    t.lines.clear();
    t.visual.clear();
    t.advances.clear();
    t.trailing.clear();
    t.width = 0;
    t.height = height;
    var end: f32 = 0;
    for row in rows {
        t.rtl.push(e.row_rtl(row.start));
        if t.visual.len < row.start {
            // Hard breaks own a logical cluster, but are excluded from both
            // adjacent visual slices. Keep the same indices in all arrays.
            t.advances.push(end);
            t.trailing.push(0);
            t.visual.push(VisualCell { row.start - 1, end, end, false });
        }
        end = 0;
        var width: f32 = 0;
        for i in row.start..row.end {
            let a = edges[2 * i];
            let b = edges[2 * i + 1];
            t.advances.push(a);
            t.trailing.push(b);
            t.visual.push(VisualCell { i, min(a, b), max(a, b), a > b });
            width = max(width, max(a, b));
            end = b;
        }
        // At a shared origin, invisible controls must precede the glyph
        // so the last cell at or before a click owns its full advance.
        sort(t.visual[row.start..row.end]) { a, b =>
            a.left < b.left || (a.left == b.left && (a.right < b.right || (a.right == b.right && a.index < b.index)))
        };
        t.finish_line(row.start, row.end, width);
    }
    t.advances.push(end);
    t.revision = e.revision;
    true
}
// Commit host measurements only for the width used by this layout pass.
// Return one if the caller must lay out again, zero if already correct.
fn fit_paragraph(tree: Tree&, index: i64, e: Editor&, text: TextLayout&) -> i64 {
    if index < 0 || index >= tree.nodes.len { return -1; }
    let node = tree.nodes[index];
    let p = node.paragraph;
    if p.height <= 0 || p.height != text.height || p.revision != e.revision || text.revision != e.revision ||
       p.count + 1 != e.boundaries.len || text.advances.len != e.boundaries.len ||
       text.wrap <= 0 || text.wrap != node.measured_width || text.lines.len == 0 { return -1; }
    for row in text.lines { if row.end - row.start > 1 && row.width > text.wrap { return -1; } }
    tree.nodes[index].paragraph.fitted_width = text.wrap;
    tree.nodes[index].paragraph.fitted_lines = text.lines.len;
    if node.intrinsic.height == text.lines.len * p.height + 2 * node.style.inset_y { 0 } else { 1 }
}
fn caret_row(lines: const TextLine[:], index: i64, upstream: bool) -> i64 {
    if lines.len == 0 { return -1; }
    var lo = 0;
    var hi = lines.len - 1;
    while lo < hi {
        let mid = lo + (hi - lo + 1) / 2;
        if lines[mid].start <= index { lo = mid; } else { hi = mid - 1; }
    }
    if upstream && lo > 0 && lines[lo - 1].end == index { lo--; }
    lo
}
fn move_row(t: TextLayout&, e: Editor&, delta: i64, extend: bool, preferred: f32&) -> bool {
    if e.composing || t.lines.len == 0 || t.revision != e.revision { return false; }
    let r = t.caret_rect(Caret { e.selection.cursor, e.upstream });
    if preferred < 0 { preferred = r.x; }
    let row = caret_row(t.lines, e.selection.cursor, e.upstream);
    let to = clamp(delta, -row, t.lines.len - 1 - row) + row;
    if to == row { return true; }
    e.select_caret(t.hit_text(preferred, (to + 0.5) * t.height), extend)
}

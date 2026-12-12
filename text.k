namespace kgpui;
import std;
import math;
import visual;
import paragraph;
import reorder;
import runs;

// Offsets are grapheme indices. A soft break has two caret positions at
// one index, distinguished by upstream affinity. Hard breaks consume a cluster.
struct TextLine { start: i64, end: i64, width: f32 }
struct Caret { index: i64, upstream: bool }
root struct TextLayout {
    measured_cells: bool, runs: HostRun[>..<],
    rtl:            bool[>..<],
    visual:         VisualCell[>..<], trailing: f32[>..<],
    lines:          TextLine[>..<], advances: f32[>..<], height: f32, width: f32, wrap: f32, revision: i64,
}
fn finish_line(t: TextLayout&, start: i64, end: i64, width: f32) {
    t.lines.push(TextLine { start, end, width });
    t.width = max(t.width, width);
}
fn typeset<F>(t: TextLayout&, e: Editor&, wrap: f32, height: f32) -> bool {
    t.runs.clear();
    t.measured_cells = false;
    t.rtl.clear();
    t.lines.clear();
    t.visual.clear();
    t.trailing.clear();
    t.advances.clear();
    t.width = 0;
    t.revision = 0;
    if e.boundaries.len == 0 || wrap < 0 || height <= 0 || !is_finite(wrap) || !is_finite(height) { return false; }
    t.height = height;
    t.wrap = wrap;
    var edges: f32[>..<] = [];
    var reorder = e.direction == Direction.Rtl;
    var total: f32 = 0;
    for i in e.boundaries.len - 1 {
        var width: f32 = 0;
        if e.hard_break(i) { total = 0; }
        else {
            let cluster = e.text[e.boundaries[i]..e.boundaries[i + 1]];
            let cp, size = utf8_decode(cluster, 0);
            let kind = if cp >= 32 && cp < 127 { BC_L } else { bidi_type(cp) };
            if kind == BC_R || kind == BC_AL || kind == BC_AN || kind >= BC_LRI { reorder = true; }
            if kind < BC_LRI || size < cluster.len { width = F(cluster); }
            total += width;
            if width < 0 || !is_finite(total) { return false; }
        }
        edges.append([0, width]);
    }
    if reorder {
        var rows: TextLine[>..<] = [];
        if !e.plan_rows(edges, wrap, rows) { return false; }
        e.reorder_edges(rows, edges);
        if !t.shape_rows(e, rows, edges, height, wrap) { return false; }
        t.measured_cells = true;
        return true;
    }
    if !e.plan_rows(edges, wrap, t.lines) { return false; }
    var x: f32 = 0;
    for j in t.lines.len {
        let row = t.lines[j];
        t.rtl.push(e.row_rtl(row.start));
        if t.advances.len < row.start { t.advances.push(x); }
        x = 0;
        for i in row.start..row.end {
            t.advances.push(x);
            x += edges[2 * i + 1];
        }
        t.lines[j].width = x;
        t.width = max(t.width, x);
    }
    t.advances.push(x);
    t.revision = e.revision;
    true
}
fn line_x(t: TextLayout&, line: TextLine, index: i64) -> f32 {
    if index >= line.end { return line.width; }
    t.advances[max(index, line.start)]
}
fn line_left(t: TextLayout&, row: i64) -> f32 {
    if t.rtl[row] { max(0.0, t.wrap - t.lines[row].width) } else { 0.0 }
}
fn caret_rect(t: TextLayout&, caret: Caret) -> Rect {
    if t.lines.len == 0 { return Rect { .. }; }
    let index = clamp(caret.index, 0, t.advances.len - 1);
    let lo = caret_row(t.lines, index, caret.upstream);
    if t.visual.len > 0 {
        let line = t.lines[lo];
        let x = if index > line.start && (caret.upstream || index == line.end) { t.trailing[index - 1] } else { t.advances[index] };
        return Rect { t.line_left(lo) + x, lo * t.height, 1, t.height };
    }
    Rect { t.line_left(lo) + t.line_x(t.lines[lo], index), lo * t.height, 1, t.height }
}
fn hit_text(t: TextLayout&, x: f32, y: f32) -> Caret {
    if t.lines.len == 0 || !is_finite(x) || !is_finite(y) { return Caret { .. }; }
    let row = clamp(y / t.height, 0.0, t.lines.len - 1) as! i64;
    let line = t.lines[row];
    let local = x - t.line_left(row);
    if line.start == line.end { return Caret { line.start, false }; }
    if t.visual.len > 0 { return visual_hit(t.visual[line.start..line.end], local); }
    var lo = line.start;
    var hi = line.end;
    while lo < hi {
        let mid = lo + (hi - lo) / 2;
        let a = t.advances[mid];
        let b = t.line_x(line, mid + 1);
        if local < a + (b - a) * 0.5 { hi = mid; } else { lo = mid + 1; }
    }
    Caret { lo, lo == line.end && row + 1 < t.lines.len && t.lines[row + 1].start == lo }
}
// Each layout belongs to one editor. Rebuild on text, width or font changes.
fn paint_text(t: TextLayout&, e: Editor&, scene: Scene&, origin: Point, mask: Rect, ink: Color, highlight: Color, focused: bool, upstream: bool = false) -> bool {
    if t.revision != e.revision || t.lines.len == 0 { return false; }
    let left = min(e.selection.cursor, e.selection.anchor);
    let right = max(e.selection.cursor, e.selection.anchor);
    let first = clamp((mask.y - origin.y) / t.height, 0.0, t.lines.len) as! i64;
    var run_index = 0;
    var fragment: u8[>..<] = [];
    while run_index < t.runs.len && t.runs[run_index].row < first { run_index++; }
    for i in first..t.lines.len {
        let y = origin.y + i * t.height;
        if y >= mask.y + mask.h { break; }
        let line = t.lines[i];
        let x = origin.x + t.line_left(i);
        if t.visual.len > 0 { if right > left && right > line.start && left <= line.end {
            t.visual_selection(scene, mask, Point { x, y }, highlight, left, right, line);
            if right > line.end && i + 1 < t.lines.len && t.lines[i + 1].start > line.end {
                scene.draw(mask, Rect { if t.rtl[i] { max(origin.x, x - 2) } else { x + line.width }, y, 2, t.height }, highlight, Paint.Fill { 0 });
            }
        } }
        else if right > line.start && left <= line.end && left != right {
            let a = t.line_x(line, left);
            var b = t.line_x(line, right);
            if right > line.end && i + 1 < t.lines.len && t.lines[i + 1].start > line.end { b += 2; }
            if b > a { scene.draw(mask, Rect { x + a, y, b - a, t.height }, highlight, Paint.Fill { 0 }); }
        }
        if run_index < t.runs.len && t.runs[run_index].row == i {
            while run_index < t.runs.len && t.runs[run_index].row == i {
                let run = t.runs[run_index];
                let a = t.advances[run.start];
                let b = t.trailing[run.end - 1];
                run.run_text(e, fragment);
                scene.label(mask, Rect { x + min(a, b), y, abs(a - b), t.height }, ink, fragment, 0, true, false, run.rtl);
                run_index++;
            }
        }
        else if t.measured_cells {
            var bytes: u8[>..<] = [];
            for cell in t.visual[line.start..line.end] {
                if cell.left == cell.right || x + cell.right <= mask.x || x + cell.left >= mask.x + mask.w { continue; }
                let cluster = e.text[e.boundaries[cell.index]..e.boundaries[cell.index + 1]];
                let box = Rect { x + cell.left, y, cell.right - cell.left, t.height };
                if cell.rtl && mirrored_cluster(cluster, bytes) {
                    scene.label(mask, box, ink, bytes, 0, true);
                }
                else { scene.label(mask, box, ink, cluster, 0, true); }
            }
        }
        else if line.start < line.end {
            scene.label(mask, Rect { x, y, line.width, t.height }, ink, e.text[e.boundaries[line.start]..e.boundaries[line.end]], 0, false, false, t.rtl[i]);
        }
    }
    if focused && left == right {
        var r = t.caret_rect(Caret { left, upstream });
        if t.wrap > 0 && r.x == t.wrap { r.x = max(0.0, t.wrap - r.w); }
        r.x += origin.x;
        r.y += origin.y;
        scene.draw(mask, r, ink, Paint.Fill { 0 });
    }
    true
}

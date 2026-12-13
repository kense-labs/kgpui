namespace kgpui;
import std;

let MAX_HISTORY_STEPS = 4096;
let MAX_HISTORY_BYTES = 16777216;

// Cursor and selection positions are grapheme indices. History stores byte
// deltas so a newly inserted combining mark can merge with an adjacent cluster.
struct Selection { anchor: i64, cursor: i64 }
struct Edit {
    before: Selection, after: Selection, start: i64,
    data:   i64, removed: i64, inserted: i64,
}
root struct Editor {
    direction:   Direction = Direction.Ltr, paragraph_rtl: bool[>..<],
    upstream:    bool,
    breaks:      u8[>..<], dictionary_ready: bool,
    revision:    i64,
    text:        u8[>..<], boundaries: i64[>..<], units: i64[>..<],
    selection:   Selection, history: Edit[>..<], bytes: u8[>..<], position: i64,
    preedit:     u8[>..<], composing: bool,
    replacement: Selection, mark_bytes: Selection, marked: Utf16Range, marked_selection: Utf16Range,
}

fn boundary_at_or_after(values: const i64[:], value: i64) -> i64 {
    var lo = 0;
    var hi = values.len - 1;
    while lo < hi {
        let mid = lo + (hi - lo) / 2;
        if values[mid] < value { lo = mid + 1; } else { hi = mid; }
    }
    lo
}
// The splice may start inside a cluster during undo. Keep the boundary
// strictly before it and recompute the suffix including any joining marks.
fn reindex_from(e: Editor&, start: i64) {
    e.paragraph_rtl.clear();
    e.breaks.clear();
    e.dictionary_ready = false;
    e.revision++;
    let keep = max(1, boundary_at_or_after(e.boundaries, start));
    e.boundaries.resize(keep, 0);
    e.units.resize(keep, 0);
    var at = e.boundaries[keep - 1];
    var units = e.units[keep - 1];
    while at < e.text.len {
        let end = next_grapheme(e.text, at);
        while at < end {
            let cp, n = utf8_decode(e.text, at);
            units += if cp > 65535 { 2 } else { 1 };
            at += n;
        }
        e.boundaries.push(at);
        e.units.push(units);
    }
}
fn reindex(e: Editor&) { e.reindex_from(0); }
fn load_text(e: Editor&, text: const u8[:]) -> bool {
    if !valid_utf8(text) { return false; }
    e.text.clear();
    e.text.append(text);
    e.reindex();
    e.history.clear();
    e.bytes.clear();
    e.cancel_composition();
    e.position = 0;
    e.upstream = false;
    e.selection = Selection { .. };
    true
}
fn select_range(e: Editor&, anchor: i64, cursor: i64) -> bool {
    if e.composing || min(anchor, cursor) < 0 || max(anchor, cursor) >= e.boundaries.len { return false; }
    e.upstream = false;
    e.selection = Selection { anchor, cursor };
    true
}
fn move_cursor(e: Editor&, forward: bool, extend: bool) {
    if e.composing || e.boundaries.len == 0 { return; }
    let s = e.selection;
    var at = clamp(s.cursor + (if forward { 1 } else { -1 }), 0, e.boundaries.len - 1);
    if !extend && s.anchor != s.cursor {
        at = if forward { max(s.anchor, s.cursor) } else { min(s.anchor, s.cursor) };
    }
    e.upstream = false;
    e.selection = Selection { if extend { s.anchor } else { at }, at };
}
fn reindex_splice(e: Editor&, start: i64, remove: i64, length: i64) {
    e.paragraph_rtl.clear();
    e.breaks.clear();
    e.dictionary_ready = false;
    e.revision++;
    let old_len = e.boundaries.len;
    let keep = max(1, boundary_at_or_after(e.boundaries, start));
    let delta = length - remove;
    var sync = boundary_at_or_after(e.boundaries, start + remove);
    var mid_b: i64[>..] = [];
    var mid_u: i64[>..] = [];
    var at = e.boundaries[keep - 1];
    var units = e.units[keep - 1];
    var synced = false;
    while at < e.text.len {
        while sync < old_len && e.boundaries[sync] + delta < at { sync++; }
        if at >= start + length && sync < old_len && e.boundaries[sync] + delta == at &&
            at > 0 && e.text[at - 1] < 128 && e.text[at - 1] != 13 && e.text[at] < 128 && e.text[at] != 10 {
            synced = true;
            break;
        }
        let end = next_grapheme(e.text, at);
        while at < end {
            let cp, n = utf8_decode(e.text, at);
            units += if cp > 65535 { 2 } else { 1 };
            at += n;
        }
        mid_b.push(at);
        mid_u.push(units);
    }
    if synced {
        let unit_delta = units - e.units[sync];
        let tail_start = sync + 1;
        let tail = old_len - tail_start;
        let dst = keep + mid_b.len;
        let total = dst + tail;
        if dst > tail_start {
            e.boundaries.resize(total, 0);
            e.units.resize(total, 0);
            for i in tail {
                let s_idx = tail_start + tail - 1 - i;
                let d_idx = dst + tail - 1 - i;
                e.boundaries[d_idx] = e.boundaries[s_idx] + delta;
                e.units[d_idx] = e.units[s_idx] + unit_delta;
            }
        } else {
            for i in tail {
                let s_idx = tail_start + i;
                let d_idx = dst + i;
                e.boundaries[d_idx] = e.boundaries[s_idx] + delta;
                e.units[d_idx] = e.units[s_idx] + unit_delta;
            }
            e.boundaries.resize(total, 0);
            e.units.resize(total, 0);
        }
        for i in mid_b.len {
            e.boundaries[keep + i] = mid_b[i];
            e.units[keep + i] = mid_u[i];
        }
        return;
    }
    e.boundaries.resize(keep, 0);
    e.units.resize(keep, 0);
    e.boundaries.append(mid_b);
    e.units.append(mid_u);
}
fn trim_history(e: Editor&) {
    if e.history.len <= MAX_HISTORY_STEPS && e.bytes.len <= MAX_HISTORY_BYTES { return; }
    var drop = 0;
    while drop < e.history.len - 1 {
        let remaining_steps = e.history.len - drop;
        let remaining_bytes = e.bytes.len - e.history[drop].data;
        if remaining_steps <= MAX_HISTORY_STEPS && remaining_bytes <= MAX_HISTORY_BYTES { break; }
        drop++;
    }
    if drop == 0 { return; }
    let byte_shift = e.history[drop].data;
    let keep_steps = e.history.len - drop;
    for i in keep_steps {
        var item = e.history[drop + i];
        item.data -= byte_shift;
        e.history[i] = item;
    }
    e.history.resize(keep_steps, Edit { .. });
    let keep_bytes = e.bytes.len - byte_shift;
    for i in keep_bytes { e.bytes[i] = e.bytes[byte_shift + i]; }
    e.bytes.resize(keep_bytes, 0);
    e.position = max(0, e.position - drop);
}
fn splice_bytes(e: Editor&, at: i64, remove: i64, source: i64, length: i64) {
    let tail = e.text.len - at - remove;
    if length > remove {
        e.text.resize(at + length + tail, 0);
        for i in tail { e.text[at + length + tail - 1 - i] = e.text[at + remove + tail - 1 - i]; }
    } else if length < remove {
        for i in tail { e.text[at + length + i] = e.text[at + remove + i]; }
        e.text.resize(at + length + tail, 0);
    }
    for i in length { e.text[at + i] = e.bytes[source + i]; }
    e.reindex_splice(at, remove, length);
}
fn replace_range(e: Editor&, left: i64, right: i64, text: const u8[:]) -> bool {
    if e.boundaries.len == 0 { e.reindex(); }
    if e.composing || left < 0 || right < left || right >= e.boundaries.len || !valid_utf8(text) { return false; }
    if left == right && text.len == 0 { return false; }
    if e.position < e.history.len {
        let offset = e.history[e.position].data;
        e.bytes.resize(offset, 0);
        while e.history.len > e.position { let dropped = e.history.pop(); }
    }
    let start = e.boundaries[left];
    let end = e.boundaries[right];
    let before = e.selection;
    let offset = e.bytes.len;
    e.bytes.append(e.text[start..end]);
    e.bytes.append(text);
    e.splice_bytes(start, end - start, offset + end - start, text.len);
    let cursor = boundary_at_or_after(e.boundaries, start + text.len);
    e.upstream = false;
    e.selection = Selection { cursor, cursor };
    e.history.push(Edit { before, e.selection, start, offset, end - start, text.len });
    e.position++;
    e.trim_history();
    true
}
fn insert_text(e: Editor&, text: const u8[:]) -> bool {
    let s = e.selection;
    e.replace_range(min(s.anchor, s.cursor), max(s.anchor, s.cursor), text)
}
fn erase(e: Editor&, backward: bool) -> bool {
    let s = e.selection;
    if s.anchor != s.cursor { return e.insert_text(""); }
    let left = if backward { s.cursor - 1 } else { s.cursor };
    e.replace_range(left, left + 1, "")
}
fn undo(e: Editor&) -> bool {
    if e.composing || e.position == 0 { return false; }
    e.position--;
    let edit = e.history[e.position];
    e.splice_bytes(edit.start, edit.inserted, edit.data, edit.removed);
    e.upstream = false;
    e.selection = edit.before;
    true
}
fn redo(e: Editor&) -> bool {
    if e.composing || e.position == e.history.len { return false; }
    let edit = e.history[e.position];
    e.splice_bytes(edit.start, edit.removed, edit.data + edit.removed, edit.inserted);
    e.upstream = false;
    e.selection = edit.after;
    e.position++;
    true
}
fn compose(e: Editor&, text: const u8[:]) -> bool {
    e.replace_and_mark(text, Utf16Range { 0, utf16_length(text) })
}
fn cancel_composition(e: Editor&) {
    e.composing = false;
    e.preedit.clear();
    e.marked = Utf16Range { .. };
    e.marked_selection = Utf16Range { .. };
    e.replacement = Selection { .. };
    e.mark_bytes = Selection { .. };
}
fn commit_composition(e: Editor&, text: const u8[:]) -> bool {
    e.composing && e.replace_text_in_range(text)
}

// UTF-16 is used by browser selection APIs and many native text services.
// Never place a caret inside a surrogate pair or grapheme cluster.
fn utf16_offset(e: Editor&, index: i64) -> i64 {
    if index < 0 || index >= e.boundaries.len { return -1; }
    e.units[index]
}
fn grapheme_offset(e: Editor&, offset: i64, round_up: bool) -> i64 {
    if offset <= 0 || e.units.len == 0 { return 0; }
    let index = boundary_at_or_after(e.units, offset);
    if !round_up && e.units[index] > offset { return index - 1; }
    index
}

// Validate both UTF-16 offsets before changing text or undo history.
fn replace_utf16(e: Editor&, text: const u8[:], anchor: i64, cursor: i64) -> bool {
    if e.composing || e.units.len == 0 || min(anchor, cursor) < 0 { return false; }
    var candidate = Editor { .. };
    if !candidate.load_text(text) || max(anchor, cursor) > candidate.units[candidate.units.len - 1] { return false; }
    let a = candidate.grapheme_offset(anchor, anchor > cursor);
    let b = candidate.grapheme_offset(cursor, cursor > anchor);
    if e.text != candidate.text {
        if e.position < e.history.len {
            let cut = e.history[e.position].data;
            e.bytes.resize(cut, 0);
            while e.history.len > e.position { let dropped = e.history.pop(); }
        }
        let before = e.selection;
        let removed = e.text.len;
        let offset = e.bytes.len;
        e.bytes.append(e.text);
        e.bytes.append(candidate.text);
        e.text.clear();
        e.text.append(candidate.text);
        e.boundaries.clear();
        e.boundaries.append(candidate.boundaries);
        e.units.clear();
        e.units.append(candidate.units);
        e.paragraph_rtl.clear();
        e.breaks.clear();
        e.dictionary_ready = false;
        e.revision++;
        let end_cursor = e.boundaries.len - 1;
        e.history.push(Edit { before, Selection { end_cursor, end_cursor }, 0, offset, removed, candidate.text.len });
        e.position++;
        e.trim_history();
    }
    e.select_range(a, b)
}

namespace kgpui;

// Units are font design units. Clusters are half-open UTF-8 byte ranges.
struct PositionedGlyph {
    id: i64, start: i64, end: i64, advance: i64, dx: i64, dy: i64, attached: bool,
}
root struct GlyphRun { glyphs: PositionedGlyph[>..<], width: i64 }

// Every offset is relative to its containing table. Empty spans denote
// absent or truncated children and never alias the parent's header.
fn ot_child(s: const u8[:], p: i64) -> const u8[:] {
    if p < 0 || p + 2 > s.len { return s[..0]; }
    let a = tt16(s, p);
    if a == 0 || a >= s.len { return s[..0]; }
    s[a..]
}
fn ot_item(s: const u8[:], i: i64) -> const u8[:] {
    if s.len < 2 || i < 0 || i >= tt16(s, 0) { return s[..0]; }
    ot_child(s, 2 + 2 * i)
}
fn ot_find(s: const u8[:], tag: const u8[:]) -> const u8[:] {
    if s.len < 2 || 2 + tt16(s, 0) * 6 > s.len { return s[..0]; }
    for i in tt16(s, 0) {
        let p = 2 + 6 * i;
        if s[p..p + 4] == tag { return ot_child(s, p + 4); }
    }
    s[..0]
}
// Both Coverage and ClassDef use sorted ranges in format 2.
fn ot_index(s: const u8[:], id: i64, classes: bool = false) -> i64 {
    let missing = if classes { 0 } else { -1 };
    if s.len < 4 { return missing; }
    let kind = tt16(s, 0);
    let count = tt16(s, 2);
    if kind == 1 && classes {
        let i = id - count;
        if s.len < 6 || i < 0 || i >= tt16(s, 4) || 8 + 2 * i > s.len { return 0; }
        return tt16(s, 6 + 2 * i);
    }
    let stride = if kind == 1 { 2 } else { 6 };
    if (kind != 1 && kind != 2) || 4 + stride * count > s.len { return missing; }
    var lo = 0;
    var hi = count;
    while lo < hi {
        let i = (lo + hi) / 2;
        let p = 4 + i * stride;
        let first = tt16(s, p);
        if id < first { hi = i; }
        else if kind == 1 {
            if id == first { return i; }
            lo = i + 1;
        } else if id > tt16(s, p + 2) { lo = i + 1; }
        else { return tt16(s, p + 4) + (if classes { 0 } else { id - first }); }
    }
    missing
}

// Select default script features, deduplicate references and preserve LookupList order.
fn ot_plan(s: const u8[:], substitutions: bool, active: bool[:], script_tag: const u8[:] = "latn") -> bool {
    if s.len < 10 || tt16(s, 0) != 1 { return false; }
    let scripts = ot_child(s, 4);
    var script = ot_find(scripts, script_tag);
    if script.len == 0 { script = ot_find(scripts, "DFLT"); }
    if script.len == 0 { return true; }
    let lang = ot_child(script, 0);
    let features = ot_child(s, 6);
    if lang.len == 0 { return true; }
    if lang.len < 6 || features.len < 2 || 6 + 2 * tt16(lang, 4) > lang.len { return false; }
    var budget = 65536;
    for i in 0..tt16(lang, 4) + 1 {
        let index = if i == 0 { tt16(lang, 2) } else { tt16(lang, 4 + i * 2) };
        if i == 0 && index == 65535 { continue; }
        let p = 2 + index * 6;
        if index >= tt16(features, 0) || p + 6 > features.len { return false; }
        let tag = features[p..p + 4];
        if i != 0 {
            if substitutions {
                if tag != "liga" && tag != "clig" && tag != "rlig" && tag != "calt" && tag != "ccmp" { continue; }
            } else if tag != "kern" && tag != "mark" && tag != "mkmk" { continue; }
        }
        let feature = ot_child(features, p + 4);
        if feature.len < 4 || 4 + 2 * tt16(feature, 2) > feature.len { return false; }
        budget -= tt16(feature, 2);
        if budget < 0 { return false; }
        for j in tt16(feature, 2) {
            let lookup = tt16(feature, 4 + j * 2);
            if lookup >= active.len { return false; }
            active[lookup] = true;
        }
    }
    true
}
fn ot_value_size(format: i64) -> i64 {
    var n = 0;
    for i in 8 { if (format & (1 << i)) != 0 { n += 2; } }
    n
}
fn ot_position(g: PositionedGlyph&, s: const u8[:], format: i64) {
    var p = 0;
    if (format & 1) != 0 { g.dx += tt_signed(tt16(s, p), 65536); p += 2; }
    if (format & 2) != 0 { g.dy += tt_signed(tt16(s, p), 65536); p += 2; }
    if (format & 4) != 0 { g.advance += tt_signed(tt16(s, p), 65536); }
}
// Return the next cursor step, or zero to try the next subtable.
fn ot_pair(s: const u8[:], glyphs: PositionedGlyph[:], a: i64, b: i64) -> i64 {
    if s.len < 10 { return 0; }
    let coverage = ot_index(ot_child(s, 2), glyphs[a].id);
    if coverage < 0 { return 0; }
    let v1 = tt16(s, 4);
    let v2 = tt16(s, 6);
    if v1 > 255 || v2 > 255 { return 0; }
    let first = ot_value_size(v1);
    let stride = first + ot_value_size(v2);
    var records = s;
    var p = 0;
    if tt16(s, 0) == 1 {
        if coverage >= tt16(s, 8) { return 0; }
        records = ot_child(s, 10 + 2 * coverage);
        if records.len < 2 { return 0; }
        let n = tt16(records, 0);
        if 2 + n * (stride + 2) > records.len { return 0; }
        var lo = 0;
        var hi = n;
        while lo < hi {
            let i = (lo + hi) / 2;
            if tt16(records, 2 + i * (stride + 2)) < glyphs[b].id { lo = i + 1; } else { hi = i; }
        }
        p = 2 + lo * (stride + 2);
        if lo == n || tt16(records, p) != glyphs[b].id { return 0; }
        p += 2;
    } else if tt16(s, 0) == 2 && s.len >= 16 {
        let left = ot_index(ot_child(s, 8), glyphs[a].id, true);
        let right = ot_index(ot_child(s, 10), glyphs[b].id, true);
        let columns = tt16(s, 14);
        if left >= tt16(s, 12) || right >= columns { return 0; }
        p = 16 + (left * columns + right) * stride;
    } else { return 0; }
    if p + stride > records.len { return 0; }
    glyphs[a].ot_position(records[p..], v1);
    glyphs[b].ot_position(records[p + first..], v2);
    if v2 != 0 { b - a + 1 } else { b - a }
}

// GSUB may match a base and a later mark across non-participating marks.
// Leave skipped marks in logical order for the subsequent GPOS pass.
struct LigatureFilter { flags: i64, classes: const u8[:], marks: const u8[:], attachment: const u8[:] }
fn skip_component(filter: LigatureFilter, id: i64) -> bool {
    if filter.flags == 0 { return false; }
    let kind = ot_index(filter.classes, id, true);
    if kind == 1 { return (filter.flags & 2) != 0; }
    if kind == 2 { return (filter.flags & 4) != 0; }
    if kind != 3 { return false; }
    if (filter.flags & 8) != 0 { return true; }
    if (filter.flags & 16) != 0 { return ot_index(filter.marks, id) < 0; }
    filter.flags >= 256 && ot_index(filter.attachment, id, true) != filter.flags / 256
}
fn ot_ligature(s: const u8[:], gdef: const u8[:], lookup: const u8[:], run: GlyphRun&, at: i64, coverage: i64, count: i64, budget: i64&) -> bool {
    if s.len < 6 || tt16(s, 0) != 1 || coverage >= tt16(s, 4) { return false; }
    let flags = tt16(lookup, 2);
    var filter = LigatureFilter { flags, ot_child(gdef, 4), gdef[..0], ot_child(gdef, 10) };
    if flags != 0 {
        if (flags & 224) != 0 || filter.classes.len == 0 { return false; }
        if (flags & 16) != 0 {
            let offset = 6 + 2 * tt16(lookup, 4);
            if offset + 2 > lookup.len { return false; }
            filter.marks = mark_filter(gdef, tt16(lookup, offset));
            if filter.marks.len == 0 { return false; }
        } else if flags >= 256 && filter.attachment.len == 0 { return false; }
        if filter.skip_component(run.glyphs[at].id) { return false; }
    }
    let group = ot_child(s, 6 + 2 * coverage);
    if group.len < 2 { return false; }
    for i in tt16(group, 0) {
        budget--;
        if budget < 0 { return false; }
        let lig = ot_item(group, i);
        if lig.len < 4 { continue; }
        let id = tt16(lig, 0);
        let n = tt16(lig, 2);
        if id >= count || n < 2 || n > run.glyphs.len - at || 2 + 2 * n > lig.len { continue; }
        var pos = at + 1;
        var matched = 1;
        while matched < n && pos < run.glyphs.len {
            budget--;
            if budget < 0 { return false; }
            let component = run.glyphs[pos].id;
            if !filter.skip_component(component) {
                if tt16(lig, 2 + 2 * matched) != component { break; }
                matched++;
            }
            pos++;
        }
        if matched != n { continue; }
        run.glyphs[at].id = id;
        run.glyphs[at].end = run.glyphs[pos - 1].end;
        var write = at + 1;
        if pos > at + n {
            for j in at + 1..pos {
                if filter.skip_component(run.glyphs[j].id) {
                    run.glyphs[write] = run.glyphs[j];
                    run.glyphs[write].start = run.glyphs[at].start;
                    run.glyphs[write].end = run.glyphs[at].end;
                    write++;
                }
            }
        }
        for j in pos..run.glyphs.len { run.glyphs[write] = run.glyphs[j]; write++; }
        for j in 1..n { let removed = run.glyphs.pop(); }
        return true;
    }
    false
}
// Format 1 stores glyph IDs, 2 stores class IDs and 3 stores Coverage offsets.
// Rule-set formats select the first input before testing the remaining inputs.
fn ot_rule(s: const u8[:], rule: const u8[:], glyphs: const PositionedGlyph[:], at: i64, chain: bool, budget: i64&) -> i64, i64 {
    let kind = tt16(s, 0);
    var p = if kind == 3 { 2 } else { 0 };
    var inputs = 0;
    for part in 3 {
        if !chain && part != 1 { continue; }
        if p + 2 > rule.len { return 0, 0; }
        let n = tt16(rule, p);
        p += 2;
        if part == 1 {
            inputs = n;
            if n == 0 { return 0, 0; }
            if !chain { p += 2; }
        }
        let skip = if part == 1 && kind != 3 { 1 } else { 0 };
        if p + 2 * (n - skip) > rule.len { return 0, 0; }
        for i in skip..n {
            budget--;
            if budget < 0 { return 0, 0; }
            let index = if part == 0 { at - 1 - i } else if part == 1 { at + i } else { at + inputs + i };
            if index < 0 || index >= glyphs.len { return 0, 0; }
            let id = glyphs[index].id;
            if kind == 3 {
                if ot_index(ot_child(s, p), id) < 0 { return 0, 0; }
            } else if kind == 2 {
                let classes = ot_child(s, if chain { 4 + 2 * part } else { 4 });
                if ot_index(classes, id, true) != tt16(rule, p) { return 0, 0; }
            } else if id != tt16(rule, p) { return 0, 0; }
            p += 2;
        }
    }
    let count_at = if chain { p } else if kind == 3 { 4 } else { 2 };
    if chain { p += 2; }
    if count_at + 2 > rule.len || p + 4 * tt16(rule, count_at) > rule.len { return 0, 0; }
    return inputs, p;
}
fn ot_context(s: const u8[:], glyphs: const PositionedGlyph[:], at: i64, chain: bool, budget: i64&) -> i64, const u8[:] {
    let kind = tt16(s, 0);
    let empty = s[..0];
    if kind == 3 {
        let n, p = ot_rule(s, s, glyphs, at, chain, budget);
        if n == 0 { return 0, empty; }
        let count = tt16(s, if chain { p - 2 } else { 4 });
        return n, s[p..p + 4 * count];
    }
    if kind != 1 && kind != 2 { return 0, empty; }
    let id = glyphs[at].id;
    let coverage = ot_index(ot_child(s, 2), id);
    if coverage < 0 { return 0, empty; }
    let base = if kind == 1 { 4 } else if chain { 10 } else { 6 };
    let index = if kind == 1 { coverage } else { ot_index(ot_child(s, if chain { 6 } else { 4 }), id, true) };
    if s.len < base + 2 || index >= tt16(s, base) { return 0, empty; }
    let group = ot_child(s, base + 2 + 2 * index);
    if group.len < 2 { return 0, empty; }
    for i in tt16(group, 0) {
        budget--;
        if budget < 0 { break; }
        let rule = ot_item(group, i);
        let n, p = ot_rule(s, rule, glyphs, at, chain, budget);
        if n > 0 {
            let count = tt16(rule, if chain { p - 2 } else { 2 });
            return n, rule[p..p + 4 * count];
        }
    }
    return 0, empty;
}
recursive fn ot_substitute(gdef: const u8[:], list: const u8[:], lookup: const u8[:], run: GlyphRun&, at: i64, count: i64, budget: i64&, depth: i64) -> i64 {
    if depth >= 8 || lookup.len < 6 || at < 0 || at >= run.glyphs.len { return 0; }
    let flags = tt16(lookup, 2);
    for i in tt16(lookup, 4) {
        budget--;
        if budget < 0 { return 0; }
        var kind = tt16(lookup, 0);
        var s = ot_child(lookup, 6 + i * 2);
        if kind == 7 && s.len >= 8 && tt16(s, 0) == 1 {
            let offset = tt32(s, 4);
            if offset < 8 || offset >= s.len { continue; }
            kind = tt16(s, 2);
            s = s[offset..];
        }
        if s.len < 6 { continue; }
        if kind == 5 || kind == 6 {
            if flags != 0 { continue; }
            let n, records = ot_context(s, run.glyphs, at, kind == 6, budget);
            if n == 0 { continue; }
            // A matched rule with no records suppresses later rules.
            var end = at + n;
            for j in 0..records.len / 4 {
                budget--;
                if budget < 0 { return 0; }
                let index = at + tt16(records, 4 * j);
                if index >= end { continue; }
                let nested = ot_item(list, tt16(records, 2 + 4 * j));
                let before = run.glyphs.len;
                let step = ot_substitute(gdef, list, nested, run, index, count, budget, depth + 1);
                end = max(at, end - (before - run.glyphs.len));
            }
            return max(1, end - at);
        }
        let id = run.glyphs[at].id;
        let coverage = ot_index(ot_child(s, 2), id);
        if coverage < 0 { continue; }
        if kind == 4 && ot_ligature(s, gdef, lookup, run, at, coverage, count, budget) { return 1; }
        if kind == 1 && flags == 0 {
            var next = count;
            if tt16(s, 0) == 1 { next = (id + tt16(s, 4)) % 65536; }
            if tt16(s, 0) == 2 && coverage < tt16(s, 4) && 8 + 2 * coverage <= s.len {
                next = tt16(s, 6 + coverage * 2);
            }
            if next < count { run.glyphs[at].id = next; return 1; }
        }
    }
    0
}
fn ot_apply(face: TrueTypeFace, run: GlyphRun&, substitutions: bool, script_tag: const u8[:] = "latn") -> bool {
    let table = if substitutions { face.substitutions } else { face.positions };
    if table.len == 0 { return true; }
    let list = ot_child(table, 8);
    let classes = ot_child(face.definitions, 4);
    var active = [false; 1024];
    if !ot_plan(table, substitutions, active, script_tag) || list.len < 2 { return false; }
    var budget = 2000000;
    for i in active.len {
        if !active[i] { continue; }
        let lookup = ot_item(list, i);
        if lookup.len < 6 || 6 + 2 * tt16(lookup, 4) > lookup.len { return false; }
        let flags = tt16(lookup, 2);
        var kind = tt16(lookup, 0);
        if !substitutions && kind == 9 {
            let wrapper = ot_child(lookup, 6);
            if wrapper.len >= 8 { kind = tt16(wrapper, 2); }
        }
        if !substitutions && (kind == 4 || kind == 6) {
            if !position_marks(face.definitions, lookup, run.glyphs, budget) { return false; }
            continue;
        }
        var at = 0;
        while at < run.glyphs.len {
            budget--;
            if budget < 0 { return false; }
            if substitutions {
                let step = ot_substitute(face.definitions, list, lookup, run, at, face.count, budget, 0);
                at += max(1, step);
                continue;
            }
            if flags != 0 && flags != 8 { break; }
            if flags == 8 && ot_index(classes, run.glyphs[at].id, true) == 3 { at++; continue; }
            var next = at + 1;
            while flags == 8 && next < run.glyphs.len && ot_index(classes, run.glyphs[next].id, true) == 3 { next++; }
            if next == run.glyphs.len { break; }
            var step = 0;
            for j in tt16(lookup, 4) {
                budget--;
                if budget < 0 { return false; }
                var s = ot_child(lookup, 6 + j * 2);
                if tt16(lookup, 0) == 9 && s.len >= 8 && tt16(s, 0) == 1 && tt16(s, 2) == 2 {
                    let offset = tt32(s, 4);
                    if offset < 8 || offset >= s.len { continue; }
                    s = s[offset..];
                } else if tt16(lookup, 0) != 2 { continue; }
                step = ot_pair(s, run.glyphs, at, next);
                if step > 0 { break; }
            }
            at += max(1, step);
        }
    }
    budget >= 0
}
fn shape_latin(face: TrueTypeFace, text: const u8[:], out: GlyphRun&) -> bool {
    face.shape_script(text, out, "latn")
}
fn shape_script(face: TrueTypeFace, text: const u8[:], out: GlyphRun&, script_tag: const u8[:]) -> bool {
    if script_tag.len != 4 || text.len > 4096 || !valid_utf8(text) { return false; }
    var run = GlyphRun { .. };
    var at = 0;
    while at < text.len {
        let cp, n = utf8_decode(text, at);
        let id = face.glyph_id(cp);
        if id == 0 { return false; }
        run.glyphs.push(PositionedGlyph { id: id, start: at, end: at + n, .. });
        at += n;
    }
    if !face.ot_apply(run, true, script_tag) { return false; }
    for i in run.glyphs.len { run.glyphs[i].advance = face.glyph_advance(run.glyphs[i].id); }
    if !face.ot_apply(run, false, script_tag) { return false; }
    out.glyphs.clear();
    out.glyphs.append(run.glyphs);
    out.width = 0;
    for glyph in run.glyphs { out.width += glyph.advance; }
    true
}

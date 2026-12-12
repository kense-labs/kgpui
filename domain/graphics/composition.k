namespace kgpui;

fn canonical_pair(a: i64, b: i64) -> i64 {
    if a < 0 || a > 0x10ffff || b < 0 || b > 0x10ffff { return 0; }
    if a >= 0x1100 && a < 0x1113 && b >= 0x1161 && b < 0x1176 {
        return 0xac00 + ((a - 0x1100) * 21 + b - 0x1161) * 28;
    }
    if a >= 0xac00 && a < 0xd7a4 && (a - 0xac00) % 28 == 0 && b > 0x11a7 && b < 0x11c3 {
        return a + b - 0x11a7;
    }
    let key = (a << 21) | b;
    var lo = 0;
    var hi = COMPOSITION_PAIRS.len;
    while lo < hi {
        let mid = (lo + hi) / 2;
        let pair = COMPOSITION_PAIRS[mid] >> 21;
        if pair == key { return COMPOSITION_PAIRS[mid] & 0x1fffff; }
        if pair < key { lo = mid + 1; } else { hi = mid; }
    }
    0
}
// Keep the longest adjacent composition actually covered by the face.
// The caller retains the full original byte interval for caret placement.
fn composed_glyph(face: TrueTypeFace, text: const u8[:], cp: i64, end: i64) -> i64, i64 {
    var id = face.glyph_id(cp);
    var finish = end;
    var scalar = cp;
    var at = end;
    while at < text.len && text[at] >= 128 {
        let next, size = utf8_decode(text, at);
        scalar = canonical_pair(scalar, next);
        if scalar == 0 { break; }
        at += size;
        let combined = face.glyph_id(scalar);
        if combined != 0 {
            finish = at;
            id = combined;
        }
    }
    return id, finish;
}

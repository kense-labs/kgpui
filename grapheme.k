// UTF-8 decoding and grapheme rules adapted from the workspace ktui/unicode.k.
// Position units in this module are bytes. See UNICODE-LICENSE.txt.
namespace kgpui;
import unicode_data;

fn utf8_decode(s: const u8[:], at: i64) -> u32, i64 {
    let b0 = s[at];
    if b0 < 0x80 { return b0, 1; }
    if b0 >= 0xC2 && b0 <= 0xDF && at + 1 < s.len {
        let b1 = s[at + 1];
        if b1 >= 0x80 && b1 <= 0xBF {
            return (((b0 as u32) & 0x1F) << 6) | ((b1 as u32) & 0x3F), 2;
        }
    }
    if b0 >= 0xE0 && b0 <= 0xEF && at + 2 < s.len {
        let b1 = s[at + 1];
        let b2 = s[at + 2];
        let valid_second = b1 >= 0x80 && b1 <= 0xBF &&
            (b0 != 0xE0 || b1 >= 0xA0) && (b0 != 0xED || b1 <= 0x9F);
        if valid_second && b2 >= 0x80 && b2 <= 0xBF {
            return (((b0 as u32) & 0x0F) << 12) | (((b1 as u32) & 0x3F) << 6) | ((b2 as u32) & 0x3F), 3;
        }
    }
    if b0 >= 0xF0 && b0 <= 0xF4 && at + 3 < s.len {
        let b1 = s[at + 1];
        let b2 = s[at + 2];
        let b3 = s[at + 3];
        let valid_second = b1 >= 0x80 && b1 <= 0xBF &&
            (b0 != 0xF0 || b1 >= 0x90) && (b0 != 0xF4 || b1 <= 0x8F);
        if valid_second && b2 >= 0x80 && b2 <= 0xBF && b3 >= 0x80 && b3 <= 0xBF {
            return (((b0 as u32) & 7) << 18) | (((b1 as u32) & 0x3F) << 12) |
                (((b2 as u32) & 0x3F) << 6) | ((b3 as u32) & 0x3F), 4;
        }
    }
    return 0xFFFD, 1;
}

fn unicode_properties(cp: u32) -> i64 {
    if cp >= 32 && cp <= 126 { return 128; }
    var lo = 0;
    var hi = UNICODE_TRANSITIONS.len;
    while hi - lo > 1 {
        let mid = (lo + hi) / 2;
        if (UNICODE_TRANSITIONS[mid] >> 9) <= cp { lo = mid; } else { hi = mid; }
    }
    return UNICODE_TRANSITIONS[lo] & 511;
}

// Unicode 17 extended grapheme boundaries, UAX #29 GB3 through GB999.
// State is scoped to the current cluster, so RI pairs restart at every boundary.
fn join_break_classes(a: i64, b: i64, odd_ri: bool, pictographic_join: bool, conjunct: bool) -> bool {
    if a == GCB_CR && b == GCB_LF { return true; }
    if (a >= GCB_CR && a <= GCB_CONTROL) || (b >= GCB_CR && b <= GCB_CONTROL) { return false; }
    if a == GCB_L && (b == GCB_L || b == GCB_V || b == GCB_LV || b == GCB_LVT) { return true; }
    if (a == GCB_LV || a == GCB_V) && (b == GCB_V || b == GCB_T) { return true; }
    if (a == GCB_LVT || a == GCB_T) && b == GCB_T { return true; }
    if b == GCB_EXTEND || b == GCB_ZWJ || b == GCB_SPACINGMARK || a == GCB_PREPEND { return true; }
    return conjunct || pictographic_join || (odd_ri && a == GCB_REGIONAL_INDICATOR && b == GCB_REGIONAL_INDICATOR);
}

fn next_grapheme(s: const u8[:], at: i64) -> i64 {
    if at < 0 || at >= s.len { return at; }
    let cp, n = utf8_decode(s, at);
    let first = unicode_properties(cp);
    var last = first & 15;

    var pict = (first & 16) != 0;
    var after_pict_zwj = false;
    var ri = last == GCB_REGIONAL_INDICATOR;
    var indic = if ((first >> 5) & 3) == 1 { 1 } else { 0 };
    var end = at + n;
    while end < s.len {
        if s[end] >= 32 && s[end] <= 126 && last != GCB_PREPEND { break; }
        let next, len = utf8_decode(s, end);
        let props = unicode_properties(next);
        let kind = props & 15;
        let incb = (props >> 5) & 3;
        let emoji_join = after_pict_zwj && (props & 16) != 0;
        if !join_break_classes(last, kind, ri, emoji_join, indic == 2 && incb == 1) { break; }
        if incb == 1 { indic = 1; }
        else if incb == 3 && indic > 0 { indic = 2; }
        else if incb == 0 { indic = 0; }
        after_pict_zwj = pict && kind == GCB_ZWJ;
        if kind != GCB_EXTEND { pict = (props & 16) != 0; }
        ri = !ri && kind == GCB_REGIONAL_INDICATOR;
        last = kind;
        end += len;
    }
    return end;
}

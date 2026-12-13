import kgpui from "..";
import std;

// shaping.ttf is tiny4.ttf with the rules from shaping.fea applied by feaLib.
// The expected IDs, placements and advances below were checked with hb-shape.
fn main() {
    let f, ok = kgpui::truetype(embed_file("shaping.ttf"));
    assert(ok);
    var run = kgpui::GlyphRun { .. };
    assert(f.shape_latin("AA", run) && run.width == 1900 && run.glyphs[0].advance == 900);
    assert(f.shape_latin("A ", run) && run.width == 1960 && run.glyphs[0].advance == 960);
    assert(f.shape_latin("OA", run) && run.glyphs.len == 2 && run.glyphs[0].id == 4);
    assert(f.shape_latin(" OA", run) && run.glyphs.len == 3 && run.glyphs[1].id == 2);
    assert(f.shape_latin("AOO", run) && run.width == 1870 && run.glyphs.len == 2);
    let first = run.glyphs[0];
    let second = run.glyphs[1];
    assert(first.id == 4 && first.start == 0 && first.end == 2 && first.advance == 920);
    assert(first.dx == 20 && first.dy == -30);
    assert(second.id == 2 && second.start == 2 && second.end == 3 && second.advance == 950 && second.dx == 10);
    assert(!f.shape_latin("AZ", run) && run.width == 1870 && run.glyphs.len == 2);
    let broken = [0xff as u8];
    assert(!f.shape_latin(broken, run) && run.width == 1870);
    let wide, valid = kgpui::truetype(embed_file("tiny12.ttf"));
    assert(valid && wide.shape_latin("𐀀A", run) && run.glyphs[1].start == 4);
    for i in f.substitutions.len {
        var short = f;
        short.substitutions = f.substitutions[..i];
        let shaped = short.shape_latin("AO OA AA", run);
        if shaped { assert(run.glyphs.len >= 1 && run.glyphs.len <= 8); }
    }
    for i in f.positions.len {
        var short = f;
        short.positions = f.positions[..i];
        let shaped = short.shape_latin("AOO", run);
        if shaped { assert(run.glyphs.len == 2); }
    }
    assert(f.shape_latin("", run) && run.glyphs.len == 0 && run.width == 0);
    // Canonical NFD->NFC cluster composition (when composite glyph exists) and original_scalars fallback.
    let accent, accent_ok = kgpui::truetype(embed_file("fallback.ttf"));
    assert(accent_ok);
    let nfd = [65 as u8, 0xcc, 0x81];
    var units: kgpui::NormalScalar[>..<] = [];
    assert(accent.original_scalars(nfd, units) && units.len == 2);
    var with_aacute = accent;
    // Format-12 cmap mapping U+00C1 (193) -> glyph 1.
    let c1_map = [0 as u8, 12, 0, 0, 0, 0, 0, 28, 0, 0, 0, 0, 0, 0, 0, 1,
                  0, 0, 0, 193, 0, 0, 0, 193, 0, 0, 0, 1];
    with_aacute.mapping = c1_map;
    assert(with_aacute.mapped_scalars(nfd, units) && units.len == 1 && units[0].cp == 193);
    print("OpenType Latin substitutions, positioning and byte clusters passed");
}

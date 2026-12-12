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
    print("OpenType Latin substitutions, positioning and byte clusters passed");
}

import kgpui from "..";
import std;

// Original geometric fonts. A, C and E encode the same square using
// explicit lines, local/global subroutines and a stem mask respectively.
// B is a closed cubic loop. D uses hflex. The CFF2 square uses blend.
fn check_cubic(data: const u8[:], wide: bool) {
    let face, ok = kgpui::truetype(data);
    assert(ok && face.cff.wide == wide && face.count == 7 && face.glyph_id(65) == 2);
    assert(face.glyph_advance(2) == 800);
    var path = kgpui::SvgPath { .. };
    let origin = kgpui::Point { 10, 100 };
    assert(face.glyph_path(1, origin, 100, path) && path.points.len == 0);
    for id in [2, 4, 6] {
        assert(face.glyph_path(id, origin, 100, path));
        assert(path.starts.len == 1 && path.points.len == 5);
        assert(path.points[0].x == 20 && path.points[0].y == 90);
        assert(path.points[2].x == 80 && path.points[2].y == 30);
        assert(path.points[4].x == 20 && path.points[4].y == 90);
    }
    assert(face.glyph_path(5, origin, 100, path) && path.points.len > 8);
    assert(face.glyph_path(3, origin, 100, path) && path.points.len > 20);
    let count = path.points.len;
    assert(!face.glyph_path(7, origin, 100, path) && path.points.len == count);
    var bad = face;
    var bytes: u8[>..] = [];
    bytes.append(face.outlines);
    let a, b = kgpui::cff_item(face.outlines, face.cff.chars, 3);
    assert(a >= 0 && b > a);
    // Truncate a fixed-point operand after the curve has already started.
    bytes[b - 1] = 255;
    bad.outlines = bytes;
    assert(!bad.glyph_path(3, origin, 100, path) && path.points.len == count);
    for n in data.len {
        let clipped, opened = kgpui::truetype(data[..n]);
        if opened { assert(clipped.glyph_path(3, origin, 100, path)); }
    }
    if !wide {
        // Replace the local routine with a self-call. The depth limit
        // must reject the glyph without replacing the previous outline.
        let start, end = kgpui::cff_item(face.outlines, face.cff.locals, 0);
        assert(start >= 0 && start + 2 <= end);
        bytes[start] = 32;
        bytes[start + 1] = 10;
        assert(!bad.glyph_path(4, origin, 100, path) && path.points.len == count);
    }
}
fn sweep(data: const u8[:]) {
    var buf: u8[>..] = [];
    buf.append(data);
    var path = kgpui::SvgPath { .. };
    var checks = 0;
    for i in data.len {
        for b in [0, 1, 12, 29, 30, 255] {
            buf[i] = b as! u8;
            let face, ok = kgpui::truetype(buf);
            if ok {
                for id in 7 {
                    let prior = path.points.len;
                    let accepted = face.glyph_path(id, kgpui::Point { .. }, 64, path);
                    if accepted { assert(path.points.len <= 131072); } else { assert(path.points.len == prior); }
                    checks++;
                }
            }
        }
        buf[i] = data[i];
    }
    print(data.len * 6, " mutations ", checks, " glyph checks");
}
fn main() {
    sweep(embed_file("cubic.otf"));
    sweep(embed_file("cubic2.otf"));
    check_cubic(embed_file("cubic.otf"), false);
    check_cubic(embed_file("cubic2.otf"), true);
    let ranges: u8[] = [0, 3, 0, 2, 0, 0, 4, 0, 3, 7, 0, 6];
    assert(kgpui::cff_fd(ranges, 1, 2) == 4 && kgpui::cff_fd(ranges, 1, 3) == 7);
    assert(kgpui::cff_fd(ranges, 1, 6) == -1 && kgpui::cff_fd(ranges[..11], 1, 0) == -1);
    let large: u8[] = [0, 4, 0, 0, 0, 1, 0, 0, 0, 0, 1, 5, 0, 1, 0, 0];
    assert(kgpui::cff_fd(large, 1, 65535) == 261);
    print("CFF and CFF2 cubic outlines, hints, subroutines, FDSelect, default blend and malformed data passed");
}

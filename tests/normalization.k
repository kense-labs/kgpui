// Unicode 17.0.0 NormalizationTest.txt. See UNICODE-LICENSE.txt.
// Each base64 row stores the part number and the five UTF-8 columns,
// each prefixed by its byte length as a big-endian unsigned short.
import kgpui from "..";
import os;
import std;
import base64;

fn main() {
    let forms = [kgpui::Normalization.NFC, kgpui::Normalization.NFD, kgpui::Normalization.NFKC, kgpui::Normalization.NFKD];
    var listed: u8[>..<] = [];
    listed.resize(0x110000, 0);
    var output: u8[>..<] = [];
    var rows = 0;
    loop {
        var line: u8[>..] = [];
        if !read_line(line) { break; }
        var data: u8[>..] = [];
        assert(base64::decode(data, line));
        var starts = [0; 5];
        var ends = [0; 5];
        var p = 1;
        for i in 5 {
            let n = (data[p] as i64) * 256 + data[p + 1];
            starts[i] = p + 2;
            p += 2 + n;
            ends[i] = p;
        }
        assert(p == data.len);
        if data[0] == 1 {
            let cp, size = kgpui::utf8_decode(data, starts[0]);
            assert(starts[0] + size == ends[0]);
            listed[cp] = 1;
        }
        for i in 5 {
            for j in 4 {
                let expected = if i >= 3 && j < 2 { j + 3 } else { j + 1 };
                assert(kgpui::normalize_utf8(data[starts[i]..ends[i]], output, forms[j]));
                if output != data[starts[expected]..ends[expected]] {
                    print("Failed row ", rows, " column ", i, " form ", j);
                    assert(false);
                }
            }
        }
        rows++;
    }
    assert(rows == 20034);
    var source: u8[>..<] = [];
    var unchanged = 0;
    for cp in 0x110000 {
        if listed[cp] != 0 || (cp >= 0xd800 && cp <= 0xdfff) { continue; }
        source.clear();
        kgpui::emit_scalar(cp, source);
        for form in forms {
            assert(kgpui::normalize_utf8(source, output, form) && output == source);
        }
        unchanged++;
    }
    print(rows * 20, " Unicode normalization comparisons and ", unchanged, " identity scalars in all four forms passed");
}

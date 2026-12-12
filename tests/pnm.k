import kgpui from "..";
import std;
fn main() {
    var img = kgpui::RenderImage { .. };
    assert(img.decode_image("P1\n# Test\n3 1\n101") && img.pixels[0] == 0 && img.pixels[4] == 255 && img.pixels[8] == 0);
    assert(img.decode_image("P2\n1 1\n10\n5") && img.pixels[0] == 128);
    assert(img.decode_image("P3 1 1 255 10 35 32") && img.pixels[0..3] == "\n# ");
    assert(img.decode_image("P4\n3 2\n@ ") && img.pixels[4] == 0 && img.pixels[20] == 0);
    assert(img.decode_image("P5\n1 1\n65535\n@\0") && img.pixels[0] == 64);
    assert(img.decode_image("P6\r\n1 1\r\n255\r\n\n# ") && img.pixels[0..3] == "\n# ");
    assert(img.decode_image("P7\nWIDTH 1\nHEIGHT 1\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\nabcd") && img.pixels == "abcd");
    let rev = img.revision;
    for bad in ["P0 1 1 1", "P1 1 1 2", "P1 4097 1 0", "P2 1 1 0 1", "P2 1 1 255 256", "P2 1 1 9999999999999999999 4", "P3 1 1 255 1 2", "P4 9 1 x", "P5 1 1 9 A", "P6 1 1 65535 abcde", "P7 WIDTH 1 HEIGHT 1 MAXVAL 255 DEPTH 2 TUPLTYPE RGB ENDHDR aa"] {
        assert(!img.decode_image(bad) && img.revision == rev && img.pixels == "abcd");
    }
    for binary in ["P4 9 2 ABCD", "P5 2 1 65535 abcd", "P6 1 1 255 rgb", "P7\nWIDTH 1\nHEIGHT 1\nMAXVAL 255\nDEPTH 2\nTUPLTYPE GRAYSCALE_ALPHA\nENDHDR\nab"] {
        for cut in binary.len { assert(!img.decode_image(binary[..cut])); }
        assert(img.decode_image(binary));
    }
    assert(img.pixels == "aaab");
    print("PBM, PGM, PPM and PAM images passed");
}

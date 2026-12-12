import kgpui from "..";
import std;
fn main() {
    for i in 16777216 {
        let color = kgpui::rgb(i);
        let back = color.to_hsla().to_rgb();
        if back != color { print("Mismatch ", i); abort("roundtrip"); }
    }
    print("All 16,777,216 RGB8 colors survived HSLA round trips");
}

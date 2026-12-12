import kgpui from "..";
import std;
fn main() {
    var pages = [kgpui::AtlasPage { .. }; 3];
    var occupied = [0; 3 * 32 * 32];
    var recycles = 0;
    var spills = 0;
    for frame in 1..101 {
        for i in 40 {
            let w = 1 + (i * 17 + frame * 11) % 18;
            let h = 1 + (i * 29 + frame * 13) % 18;
            let slot = kgpui::atlas_placement(pages, 32, w, h, frame);
            if slot.page < 0 {
                for page in pages { assert(page.used == frame); }
                spills++;
                continue;
            }
            assert(slot.x >= 0 && slot.x + w <= 32 && slot.y >= 0 && slot.y + h <= 32);
            let start = slot.page * 32 * 32;
            if slot.recycle {
                assert(pages[slot.page].used < frame);
                for page in pages { assert(page.used >= pages[slot.page].used); }
                for j in 0..32 * 32 { occupied[start + j] = 0; }
                recycles++;
            }
            for y in slot.y..slot.y + h {
                for x in slot.x..slot.x + w {
                    let index = start + y * 32 + x;
                    assert(occupied[index] == 0);
                    occupied[index] = frame;
                }
            }
            pages[slot.page] = slot.next;
        }
    }
    assert(spills > 0 && recycles > 0);
    assert(kgpui::atlas_placement(pages, 32, 33, 1, 101).page < 0);
    assert(kgpui::atlas_placement(pages, 32, 1, 0, 101).page < 0);
    print("4000 atlas placement attempts passed");
}

import kgpui from "..";
import std;
fn main() {
    var output: u8[>..<] = [];
    assert(kgpui::normalize_utf8("Åﬁ각", output) && output == "Åﬁ각");
    assert(kgpui::normalize_utf8("Åﬁ각", output, kgpui::Normalization.NFKC) && output == "Åfi각");
    assert(kgpui::normalize_utf8("Åﬁ각", output, kgpui::Normalization.NFKD) && output == "Åfi각");
    let bad: u8[2] = [192, 128];
    assert(!kgpui::normalize_utf8(bad, output) && output == "Åfi각");
    assert(kgpui::normalize_utf8("", output) && output.len == 0);
    var units: kgpui::NormalScalar[>..<] = [];
    assert(kgpui::normalized_scalars("A̅́", units) && units.len == 3);
    assert(kgpui::normalized_scalars("Á̧", units) && units.len == 2);
    assert(units[0].cp == 193 && units[0].start == 0 && units[0].end == 5);
    assert(units[1].cp == 807 && units[1].start == 1 && units[1].end == 3);
    assert(!kgpui::normalized_scalars(bad, units) && units.len == 2);
    assert(kgpui::normalized_scalars("각", units, kgpui::Normalization.NFD) && units.len == 3);
    for u in units { assert(u.start == 0 && u.end == 3); }
    var input: u8[>..<] = [];
    for i in 8192 {
        kgpui::emit_scalar(769, input);
        kgpui::emit_scalar(807, input);
    }
    assert(kgpui::normalized_scalars(input, units) && units.len == 16384);
    for i in 8192 { assert(units[i].start == i * 4 + 2 && units[i + 8192].start == i * 4); }
    print("Canonical ordering, blocking, compatibility and original source spans passed");
}

import kgpui from "..";
import std;
fn main() {
    let legacy: kgpui::Paint = kgpui::Paint.Text { 0, 1, 16, true, false, false };
    match legacy { Text t => assert(t.weight == 0), _ => assert(false), }
    let regular, ok = kgpui::truetype(embed_file("family.ttc"), 0);
    let medium, valid = kgpui::truetype(embed_file("family.ttc"), 1);
    assert(ok && valid);
    let faces = [regular, medium];
    var layout = kgpui::LabelLayout { .. };
    for step in 1000 {
        let w = step + 1;
        assert(layout.layout_weighted(faces, "A", 20, w));
        assert(layout.glyphs.len == 1 && layout.glyphs[0].face == kgpui::match_font(faces, "Kense 𐀀", w));
    }
    assert(layout.layout_weighted(faces, "𐀀", 20, 300) && layout.glyphs[0].face == 1);
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var scene = kgpui::Scene { .. };
    let view = kgpui::Rect { 0, 0, 180, 160 };
    let built = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, kgpui::div(1).text_size(20).font_weight(500).line_height(30).text_color(kgpui::rgba(kgpui::gray(20), 0.5)).opacity(0.5));
        let first = draft.child(root, kgpui::div(2).bg(kgpui::white()), "A\r\nA\n");
        let second = draft.child(root, kgpui::div(3).font_weight(300).text_color(kgpui::gray(80)).line_height(24), "A");
        let last = draft.child(root, kgpui::div(4).text_size(10), "A");
        assert(draft.measure_fonts(faces, 14, 2));
    };
    assert(built && ui.records[1].element.content.height == 90 && ui.records[2].element.content.height == 24);
    assert(ui.records[1].element.content.width == 2 * ui.records[3].element.content.width);
    assert(ui.paint_elements(tree, state, scene) && scene.commands.len == 5);
    assert(scene.commands[0].opacity == 0.5 && scene.commands[1].opacity == 0.25 && scene.commands[3].opacity == 0.5);
    assert(scene.commands[2].rect.y - scene.commands[1].rect.y == 30);
    assert(scene.commands[3].ink.r == 80 && scene.commands[4].ink.r == 20);
    for i in 1..5 {
        match scene.commands[i].paint {
            Text t => {
                assert(t.weight == (if i == 3 { 300 } else { 500 }));
                assert(t.size == (if i == 4 { 10 } else { 20 }));
            },
            _ => assert(false),
        }
    }
    assert(scene.rasterize_label_fonts(1, faces, 7, 1) && scene.commands[1].opacity == 0.25);
    assert(kgpui::label_rows("A A A\r\n") == 4);
    for bad in [kgpui::div(1).font_weight(0), kgpui::div(1).font_weight(1001), kgpui::div(1).line_height(-1), kgpui::div(1).text_size(513)] {
        let accepted = ui.render_elements(tree, state, view) { draft => let item = draft.child(-1, bad, "A"); };
        assert(!accepted && ui.records.len == 4 && tree.nodes.len == 4);
    }
    let mono_ok = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, kgpui::div(1).font_mono());
        let child_m = draft.child(root, kgpui::div(2), "A");
        let child_p = draft.child(root, kgpui::div(3).font_mono(false), "A");
        assert(draft.measure_fonts(faces, 14, 2));
    };
    assert(mono_ok && ui.paint_elements(tree, state, scene) && scene.commands.len == 2);
    match scene.commands[0].paint { Text t => assert(t.mono), _ => assert(false), }
    match scene.commands[1].paint { Text t => assert(!t.mono), _ => assert(false), }
    print("1000 weights, stable ids, fallback, inherited colors, multiline metrics and raster opacity passed");
}

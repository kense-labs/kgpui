import kgpui from "..";
import std;
fn main() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var scene = kgpui::Scene { .. };
    var semantics = kgpui::Semantics { .. };
    let text = "Á👩‍💻汉字XY";
    for width in 1..8 {
        for max_lines in 1..8 {
            let view = kgpui::Rect { 0, 0, width * 10, 200 };
            let built = ui.render_elements(tree, state, view) { draft =>
                let root = draft.child(-1, kgpui::div(1).line_height(20).text_right().whitespace_normal());
                let a = draft.child(root, kgpui::div(2).line_clamp(max_lines), text);
                let b = draft.child(root, kgpui::div(3).text_center().truncate(), "abcdefgh");
                let measured = draft.measure_elements() { bytes, size =>
                    var i = 0;
                    var n = 0;
                    while i < bytes.len { i = kgpui::next_grapheme(bytes, i); n++; }
                    kgpui::Size { n * 10, 16 }
                };
                assert(measured);
            };
            let total = (6 + width - 1) / width;
            let rows = min(total, max_lines);
            assert(built && tree.nodes[1].bounds.h == rows * 20 && tree.nodes[2].bounds.y == rows * 20);
            assert(ui.paint_elements(tree, state, scene) && scene.commands.len == rows + 1);
            var pos = 0;
            for j in rows {
                let start = pos;
                let span = if width == 5 && j == 0 { 4 } else { width };
                for k in span { if pos < text.len { pos = kgpui::next_grapheme(text, pos); } }
                let cmd = scene.commands[j];
                assert(cmd.rect.y == j * 20 && cmd.rect.h == 20);
                match cmd.paint {
                    Text t => {
                        let clipped = j == rows - 1 && total > rows;
                        assert(t.right && !t.left && t.ellipsis == clipped);
                        assert(scene.bytes[t.start..t.start + t.length] == str(text[start..pos], if clipped { "…" } else { "" }));
                    },
                    _ => assert(false),
                }
            }
            match scene.commands[rows].paint {
                Text t => assert(!t.left && !t.right && t.ellipsis),
                _ => assert(false),
            }
            assert(ui.describe_elements(tree, state, semantics));
            assert(semantics.bytes[..text.len] == text);
        }
    }
    for i in 1..17 {
        tree.layout(kgpui::Rect { 0, 0, if i % 2 == 0 { 10 } else { 70 }, 200 });
        let count = if i % 2 == 0 { 6 } else { 1 };
        assert(tree.nodes[1].bounds.h == count * 20);
        assert(ui.paint_elements(tree, state, scene) && scene.commands.len == count + 1);
    }
    let multi = ui.render_elements(tree, state, kgpui::Rect { 0, 0, 200, 200 }) { draft =>
        let root = draft.child(-1, kgpui::div(1).whitespace_normal().text_left());
        let foo = draft.child(root, kgpui::div(2), "One\r\n\nTwo");
        let bar = draft.child(root, kgpui::div(3).line_clamp(2), "A\nB\nC");
        assert(draft.measure_elements() { bytes, size => kgpui::Size { bytes.len * 10, 20 } });
    };
    assert(multi && tree.nodes[1].bounds.h == 60 && tree.nodes[2].bounds.h == 40);
    assert(ui.paint_elements(tree, state, scene) && scene.commands.len == 4);
    assert(scene.commands[1].rect.y == 40 && scene.bytes == "OneTwoAB…");
    let before = tree.nodes.len;
    let invalid = ui.render_elements(tree, state, kgpui::Rect { 0, 0, 10, 20 }) { draft =>
        let root = draft.child(-1, kgpui::div(1).line_clamp(0), "X");
    };
    assert(!invalid && tree.nodes.len == before);
    print("Grapheme wrap, line clamp, inherited alignment, ellipsis and semantics passed");
}

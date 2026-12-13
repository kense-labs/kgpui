import kgpui from "..";
import std;

fn main() {
    // 1) Pure partition & overlapping highlight merge checks.
    let sample = "Open docs now";
    let h1 = kgpui::TextHighlight { 5, 9, kgpui::HighlightStyle { has_color: true, color: kgpui::rgb(0x2563eb).ink, underline: true, tag: 42, .. } };
    let h2 = kgpui::TextHighlight { 7, 13, kgpui::HighlightStyle { has_background: true, background: kgpui::rgb(0xfef08a).ink, weight: 700, .. } };
    var runs: kgpui::StyledRun[>..<] = [];
    assert(kgpui::resolve_styled_runs(sample, [h1, h2], runs));
    // Expected cuts: [0..5), [5..7), [7..9), [9..13)
    assert(runs.len == 4);
    assert(runs[0].start == 0 && runs[0].end == 5 && !runs[0].style.has_color && runs[0].style.tag == 0);
    assert(runs[1].start == 5 && runs[1].end == 7 && runs[1].style.underline && runs[1].style.tag == 42 && !runs[1].style.has_background);
    // Overlap [7..9) combines color/underline/tag from h1 with background/weight from h2!
    assert(runs[2].start == 7 && runs[2].end == 9 && runs[2].style.has_color && runs[2].style.has_background && runs[2].style.underline && runs[2].style.weight == 700 && runs[2].style.tag == 42);
    assert(runs[3].start == 9 && runs[3].end == 13 && runs[3].style.has_background && !runs[3].style.underline && runs[3].style.tag == 0);

    // 2) UTF-8 multi-byte validation rejects mid-codepoint offsets cleanly.
    let utf8_text = "你好world";
    assert(!kgpui::valid_highlights(utf8_text, [kgpui::TextHighlight { 1, 3, kgpui::HighlightStyle { .. } }]));
    assert(kgpui::valid_highlights(utf8_text, [kgpui::TextHighlight { 0, 6, kgpui::HighlightStyle { underline: true, tag: 7, .. } }]));

    // 3) Mounted StyledText & InteractiveText hit-testing + scene emission + rollback.
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let vp = kgpui::Rect { 0, 0, 260, 60 };
    let built = ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).w(260).h(60));
        // 13 ASCII graphemes over 130px -> exactly 10px per grapheme!
        let lbl = draft.child(root, kgpui::div(2).w(130).h(24).text_color(kgpui::white()), sample);
        assert(draft.styled_text(lbl, [h1, h2]));
    };
    assert(built);
    // "Open " = 0..50px (tag 0); "docs" = 50..90px (tag 42); " now" = 90..130px (tag 0)
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 25, 12 }) == 0);
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 55, 12 }) == 42);
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 85, 12 }) == 42);
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 110, 12 }) == 0);

    var scene = kgpui::Scene { .. };
    assert(ui.paint_elements(tree, state, scene));
    var text_cmds = 0;
    var bg_cmds = 0;
    var ul_cmds = 0;
    for cmd in scene.commands {
        match cmd.paint {
            Text => { text_cmds++; },
            Fill => {
                if cmd.rect.h == 1 { ul_cmds++; }
                else if cmd.ink == kgpui::rgb(0xfef08a).ink { bg_cmds++; }
            },
            _ => {},
        }
    }
    assert(text_cmds == 4 && bg_cmds == 2 && ul_cmds == 2);

    // Invalid highlight rolls back cleanly.
    let prev_hl = ui.highlights.len;
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1));
        let lbl = draft.child(root, kgpui::div(2).w(100).h(24), utf8_text);
        let bad = draft.styled_text(lbl, [kgpui::TextHighlight { 1, 6, kgpui::HighlightStyle { .. } }]);
    });
    assert(ui.highlights.len == prev_hl);

    print("StyledText span partitioning, overlap merging, UTF-8 validation, InteractiveText hit-testing and rollback passed");
}

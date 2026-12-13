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

    // 3) Mounted StyledText & InteractiveText: natural advances (never stretched to oversized box!).
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    let vp = kgpui::Rect { 0, 0, 500, 60 };
    let built = ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).w(500).h(60));
        // Default 14px narrow advance = 8.4px/char -> "Open "=[0..42), "docs"=[42..75.6), " now"=[75.6..109.2)
        // Must NOT stretch across the 500px container!
        let lbl = draft.child(root, kgpui::div(2).w(500).h(24).text_color(kgpui::white()), sample);
        assert(draft.styled_text(lbl, [h1, h2]));
    };
    assert(built);
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 25, 12 }) == 0);
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 45, 12 }) == 42);
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 72, 12 }) == 42);
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 90, 12 }) == 0);
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 250, 12 }) == 0);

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

    // 4) Measured proportional advances + multi-line wrapping via measure_styled!
    let wrap_text = "ii WW docs";
    let wrap_hl = [kgpui::TextHighlight { 6, 10, kgpui::HighlightStyle { underline: true, tag: 77, .. } }];
    assert(ui.render_elements(tree, state, kgpui::Rect { 0, 0, 60, 60 }) { draft =>
        let r2 = draft.child(-1, kgpui::div(1).w(60).h(60));
        let m_lbl = draft.child(r2, kgpui::div(2).w(60).h(40).whitespace_normal().line_height(20), wrap_text);
        assert(draft.styled_text(m_lbl, wrap_hl));
        assert(draft.measure_styled() { s, e =>
            // Narrow 'i' = 4px, space = 6px, wide 'W' = 14px, other = 8px.
            var w: f32 = 0;
            for b in s { w += if b == 105 { 4.0 } else if b == 87 { 14.0 } else if b == 32 { 6.0 } else { 8.0 }; }
            kgpui::Size { w, 20 }
        });
    });
    // Row 0 ("ii WW ", 4+4+6+14+14+6 = 48px) -> y=0..20, tag 0; Row 1 ("docs", 32px) -> y=20..40, x=0..32 -> tag 77!
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 15, 10 }) == 0);
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 15, 30 }) == 77);
    assert(ui.hit_interactive_text(tree, 2, kgpui::Point { 45, 30 }) == 0);

    // Invalid highlight rolls back cleanly.
    let prev_hl = ui.highlights.len;
    assert(!ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1));
        let lbl = draft.child(root, kgpui::div(2).w(100).h(24), utf8_text);
        let bad = draft.styled_text(lbl, [kgpui::TextHighlight { 1, 6, kgpui::HighlightStyle { .. } }]);
    });
    assert(ui.highlights.len == prev_hl);

    // 5) Opacity on StyledText must NOT double-multiply highlight bg_alpha (must be bg_alpha * alpha, not bg_alpha * alpha^2).
    let op_hl = [kgpui::TextHighlight { 0, 4, kgpui::HighlightStyle { has_background: true, background: kgpui::rgb(0x22c55e).ink, bg_alpha: 0.8, .. } }];
    assert(ui.render_elements(tree, state, vp) { draft =>
        let root = draft.child(-1, kgpui::div(1).w(200).h(40).opacity(0.5));
        let lbl = draft.child(root, kgpui::div(2).w(200).h(24).text_color(kgpui::white()), "code");
        assert(draft.styled_text(lbl, op_hl));
    });
    assert(ui.paint_elements(tree, state, scene));
    var checked_bg = false;
    for cmd in scene.commands {
        match cmd.paint {
            Fill => {
                if cmd.ink == kgpui::rgb(0x22c55e).ink {
                    assert(cmd.opacity > 0.39 && cmd.opacity < 0.41);
                    checked_bg = true;
                }
            },
            _ => {},
        }
    }
    assert(checked_bg);

    print("StyledText span partitioning, overlap merging, UTF-8 validation, InteractiveText hit-testing and rollback passed");
}

import kgpui from "..";
import std;
import dictionary;

fn main() {
    key_ranges();
    let base = kgpui::div(7);
    assert(base.rounded_full().rounded_none().corners == kgpui::uniform_corners(0));
    assert(base.rounded_t(1).rounded_b(3).rounded_tr(2).rounded_bl(4).corners == kgpui::CornerRadii { 1, 2, 3, 4 });
    assert(base.rounded_l(2).rounded_r(3).corners == kgpui::CornerRadii { 2, 3, 3, 2 });
    assert(base.border_x_1().border_y_1().widths == kgpui::uniform_border(1));
    assert(base.border_t(1).border_r(2).border_b(3).border_l(4).widths == kgpui::BorderWidths { 1, 2, 3, 4 });
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var scene = kgpui::Scene { .. };
    let view = kgpui::Rect { 0, 0, 100, 80 };
    let presets = [base.shadow_xs(), base.shadow_sm(), base.shadow_md(), base.shadow_lg(), base.shadow_xl(), base.shadow_2xl(), base.shadow_lg().shadow_none()];
    let count = [1, 2, 2, 2, 2, 1, 0];
    for i in presets.len {
        let built = ui.render_elements(tree, state, view) { draft =>
            let root = draft.child(-1, presets[i].rounded_full());
        };
        assert(built && ui.shadows.len == count[i]);
        assert(ui.paint_elements(tree, state, scene) && scene.commands.len == count[i]);
    }
    let drop = kgpui::BoxShadow { offset: kgpui::Point { 8, 0 }, ink: kgpui::gray(12), .. };
    let inset = kgpui::BoxShadow { spread_radius: 4, ink: kgpui::gray(80), inset: true, .. };
    let high = 9007199254740991;
    let built = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, kgpui::div(1).opacity(0.5));
        let panel = draft.child(root, kgpui::div(high - 1).square(40).border_2().border_color(kgpui::gray(40)).rounded_full().bg(kgpui::white()).opacity(0.5));
        assert(draft.set_shadows(panel, [inset, drop, drop]));
        let inner = draft.child(panel, kgpui::div(high).square(50).rounded(2).bg(kgpui::white()).border_1().border_color(kgpui::gray(11)));
        let next = draft.child(root, kgpui::div(4).square(30).bg(kgpui::white()));
    };
    assert(built && ui.shadows.len == 3);
    for scale in [1.0 as f32, 1.5, 2.0] {
        assert(ui.paint_elements(tree, state, scene, scale));
        assert(scene.commands.len == 8);
        for i in 7 { assert(scene.commands[i].opacity == 0.25); }
        assert(scene.commands[7].opacity == 0.5);
        let order = [high - 3, high - 2, high - 1, high - 4, high, high - 5, high - 6];
        for i in order.len {
            match scene.commands[i].paint {
                Image img => { assert(img.key == order[i]); },
                _ => { assert(false); },
            }
        }
        let keep = scene.images.get(high - 1);
        assert(keep && keep.width == 40 * scale && keep.height == 40 * scale);
    }
    let invalid = kgpui::BoxShadow { blur_radius: -1, .. };
    for i in 2 {
        let rejected = ui.render_elements(tree, state, view) { draft =>
            let root = draft.child(-1, if i == 0 { base.shadow(invalid) } else { base });
            if i == 1 { assert(!draft.set_shadows(root, [drop, invalid])); }
        };
        assert(!rejected && ui.shadows.len == 3 && ui.paint_elements(tree, state, scene) && scene.commands.len == 8);
    }
    let edge = ui.render_elements(tree, state, view) { draft =>
        let root = draft.child(-1, kgpui::div(1).opacity(0.5).overflow_hidden());
        let pane = draft.child(root, base.absolute().inset_left(-20).top(15).square(20).shadow(drop).bg(kgpui::white()));
    };
    assert(edge && ui.paint_elements(tree, state, scene) && scene.commands.len == 1);
    assert(scene.commands[0].rect == kgpui::Rect { 0, 15, 8, 20 } && scene.commands[0].opacity == 0.5);
    print("Shadow presets, clipping, corner overrides, image keys, border order and rollback passed");
}

// Compare the descending allocator with an independent search over intervals.
fn key_ranges() {
    for mask in 256 {
        var tree = kgpui::Tree { .. };
        var scene = kgpui::Scene { .. };
        for i in 8 {
            if (mask & (1 << i)) == 0 { continue; }
            if i % 2 == 0 {
                let added = tree.ids.insert(i + 1, i);
            } else {
                let added = scene.images.insert(i + 1, kgpui::ImageRef { .. });
            }
        }
        for a in 1..5 {
            for b in 1..5 {
                var keys = kgpui::DecorationKeys { next: 8 };
                var limit = 8;
                for n in [a, b] {
                    var expected = 0;
                    for start in 1..limit + 1 {
                        let bits = ((1 << n) - 1) << (start - 1);
                        if start + n - 1 <= limit && (bits & mask) == 0 { expected = start; }
                    }
                    let actual = keys.reserve_decorations(tree, scene, n);
                    assert(actual == expected);
                    limit = max(0, expected - 1);
                    assert(keys.next == limit);
                }
            }
        }
    }
}

import kgpui from "..";
import kgpui.browser;
fn main() {
    var ui = kgpui::Elements { .. };
    var tree = kgpui::Tree { .. };
    var state = kgpui::State { .. };
    var scene = kgpui::Scene { .. };
    let built = ui.render_elements(tree, state, kgpui::Rect { 0, 0, 180, 120 }) { draft =>
        let root = draft.child(-1, kgpui::div(1).flex().bg(kgpui::white()).items_center().justify_center());
        let frame = draft.child(root, kgpui::div(2).w(100).h(60).flex_none().px(6).pt(9).pb(5).border_2().border_color(kgpui::gray(0)).bg(kgpui::rgb(0xcccccc)).overflow_hidden());
        let item = draft.child(frame, kgpui::div(3).w(150).h_full().bg(kgpui::rgb(0x224466)));
    };
    assert(built && ui.paint_elements(tree, state, scene));
    browser::present(scene);
}

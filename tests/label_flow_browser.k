import kgpui from "..";
import kgpui.browser;
fn main() {
    var scene = kgpui::Scene { .. };
    let view = kgpui::Rect { 0, 0, 240, 150 };
    scene.draw(view, view, kgpui::gray(255), kgpui::Paint.Fill { 0 });
    scene.label(view, kgpui::Rect { 0, 0, 240, 50 }, kgpui::gray(0), "AO", 40, true);
    scene.label(view, kgpui::Rect { 0, 50, 240, 50 }, kgpui::gray(0), "AO", 40);
    scene.label(view, kgpui::Rect { 0, 100, 240, 50 }, kgpui::gray(0), "AO", 40, false, false, false, 700, true);
    browser::present(scene);
}

import kgpui from "..";
import kgpui.browser;
import std;
fn main() {
    var scene = kgpui::Scene { .. };
    let view = kgpui::Rect { 0, 0, 60, 20 };
    scene.draw(view, view, kgpui::gray(255), kgpui::Paint.Fill { 0 });
    scene.draw(view, kgpui::Rect { 0, 0, 20, 20 }, kgpui::gray(0), kgpui::Paint.Fill { 0 });
    scene.commands[1].opacity = 0.25;
    let rgba = [0 as u8, 0, 0, 128];
    assert(scene.image_rgba(view, kgpui::Rect { 20, 0, 20, 20 }, 1, 1, 1, 1, rgba));
    scene.commands[2].opacity = 0.5;
    scene.draw(view, kgpui::Rect { 40, 0, 20, 20 }, kgpui::gray(0), kgpui::Paint.Fill { 0 });
    browser::present(scene);
}

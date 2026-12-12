import kgpui from "..";
import kgpui.windows;
import gfx;
import binary;
import std;

fn commands() {
    var data: u8[>..] = [];
    let move = kgpui::WindowRequest { kgpui::WindowOp.Move, -1920, -120 };
    assert(windows::write_window_request(move, data));
    for i in data.len { assert(!windows::read_window_request(data[..i]).valid_request()); }
    assert(windows::read_window_request(data) == move);
    data[1] = 255;
    assert(!windows::read_window_request(data).valid_request());
    data[1] = 0;
    assert(!windows::read_window_request(data).valid_request());
    for op in [kgpui::WindowOp.Minimize, kgpui::WindowOp.Maximize, kgpui::WindowOp.Restore,
               kgpui::WindowOp.Raise, kgpui::WindowOp.EnterFullscreen, kgpui::WindowOp.ExitFullscreen] {
        data.clear();
        let cmd = kgpui::WindowRequest { op, 0, 0 };
        assert(windows::write_window_request(cmd, data) && windows::read_window_request(data) == cmd);
        assert(!windows::write_window_request(kgpui::WindowRequest { op, 1, 0 }, data));
    }
    assert(!windows::write_window_request(kgpui::WindowRequest { kgpui::WindowOp.Resize, 16385, 1 }, data));
}
fn screens() {
    let a = kgpui::DisplayInfo { 5, kgpui::Rect { 0, 0, 1440, 900 }, kgpui::Rect { 0, 22, 1440, 850 }, 2, true };
    let b = kgpui::DisplayInfo { 4294967295, kgpui::Rect { -1920, -120, 1920, 1080 }, kgpui::Rect { -1920, -98, 1920, 1058 }, 1, false };
    var data: u8[>..]                  = [];
    var out:  kgpui::DisplayInfo[>..<] = [];
    assert(windows::encode_displays([a, b], data) && windows::decode_displays(data, out));
    assert(out.len == 2 && out[0] == a && out[1] == b);
    for i in data.len { assert(!windows::decode_displays(data[..i], out) && out[1] == b); }
    data[44] = 0;
    assert(!windows::decode_displays(data, out));
    data[44] = 1;
    data[85] = 1;
    assert(!windows::decode_displays(data, out));
    data[85] = 0;
    for i in 0..4 { data[45 + i] = data[4 + i]; }
    assert(!windows::decode_displays(data, out) && out.len == 2 && out[1] == b);
}
fn frame() {
    var s = windows::Surface { .. };
    let g = kgpui::WindowGeometry { 7, kgpui::Rect { -1400, 40, 640, 480 }, kgpui::Point { 1280, 960 }, false, true, false };
    var data: u8[>..] = [];
    for v in [1280, 960, 2] { binary::write_f32le(data, v); }
    data.push(161);
    windows::write_geometry(g, data);
    windows::put(data, 0);
    binary::write_i64le(data, 0);
    data.push(0);
    windows::put(data, 0);
    assert(s.decode_frame(data) && s.geometry_changed && s.display_changed && s.geometry == g);
    assert(s.decode_frame(data) && !s.geometry_changed && !s.display_changed);
    for i in data.len { assert(!s.decode_frame(data[..i]) && s.geometry == g); }
    data[41] = 8;
    assert(!s.decode_frame(data) && s.geometry == g);
    data[41] = 4;
    assert(s.decode_frame(data) && s.geometry_changed && !s.display_changed && s.geometry.fullscreen);
    data[13] = 8;
    assert(s.decode_frame(data) && s.display_changed && s.geometry.display == 8);
}
fn main() {
    commands();
    screens();
    frame();
    print("Window commands, signed placement, multiple display scales, frame changes and invalid snapshots passed");
}

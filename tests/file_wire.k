import kgpui from "..";
import kgpui.windows;
import gfx;
import binary;
import std;

fn main() {
    let id = 4294967340;
    var zones: kgpui::Target[>..<] = [];
    var data:  u8[>..]             = [];
    windows::put(data, 1);
    binary::write_i64le(data, id);
    windows::put_rect(data, kgpui::Rect { -2, 1, 10, 30 });
    data.push(0);
    assert(windows::decode_zones(data, zones) && !zones[0].enabled && zones[0].id == id);
    data[28] = 2;
    assert(!windows::decode_zones(data, zones) && zones.len == 0);
    for i in data.len { assert(!windows::decode_zones(data[..i], zones)); }
    var files = kgpui::ClipboardItem { .. };
    assert(files.add_entry(kgpui::ClipboardKind.Path, "/tmp/🍎 A"));
    assert(files.add_entry(kgpui::ClipboardKind.Path, "/tmp/中文"));
    let pos = kgpui::Point { 2, 8 };
    var drag = kgpui::FileDrag { .. };
    var drops = kgpui::FileDrops { .. };
    assert(drag.enter_files(pos, id) && drops.record_drop(drag, kgpui::FileDropPhase.Entered, files));
    assert(drag.submit_files(1, pos, id) && drops.record_drop(drag, kgpui::FileDropPhase.Submit, files));
    drops.events[1].result = kgpui::FileDropResult.Move;
    drops.events.push(kgpui::FileDropEvent { phase: kgpui::FileDropPhase.Ended, session: 99, position: pos, result: kgpui::FileDropResult.Copy, .. });
    var batch = windows::InputBatch { accepts_files: true, accessible: true, ax_version: 9, .. };
    assert(batch.append_mark("字", 1, 0));
    data.clear();
    for v in [120, 90, 1] { binary::write_f32le(data, v); }
    data.push(0);
    windows::put(data, 1);
    binary::write_i64le(data, 0);
    data.push(0);
    windows::put(data, 0);
    windows::write_event(data, batch.events[0]);
    batch.write_marks(data);
    let offset = data.len;
    assert(windows::write_drops(drops, data));
    assert(batch.write_accessibility(data));
    var s = windows::Surface { accepts_files: true, ax_version: 9, ax_generation: 1, .. };
    assert(s.decode_frame(data) && s.drop_events.len == 3 && s.mark_bytes == "字");
    assert(s.drop_paths.len == 4 && s.drop_events[1].target == id && s.drop_events[1].result == kgpui::FileDropResult.Move);
    assert(s.drop_events[2].session == 99 && s.drop_events[2].result == kgpui::FileDropResult.Copy);
    for i in data.len {
        assert(!s.decode_frame(data[..i]) && s.drop_events.len == 0 && s.drop_bytes.len == 0);
    }
    for index in [3, 4, 5, 13, 21, 33, 37, 38, 39] {
        let old = data[offset + index];
        data[offset + index] = 255;
        assert(!s.decode_frame(data) && s.drop_events.len == 0);
        data[offset + index] = old;
    }
    assert(s.decode_frame(data));
    data.push(0);
    assert(!s.decode_frame(data) && s.drop_events.len == 0);
    print(data.len - 1, " truncated file reports rejected, IME and accessibility preserved");
}

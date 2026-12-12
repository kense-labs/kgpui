import kgpui from "..";
import kgpui.windows;
import gfx;
import binary;
import std;

fn main() {
    var batch = windows::InputBatch { .. };
    let text = gfx::Event { kind: gfx::EVENT_TEXT, codepoint: 97, .. };
    let mark = gfx::Event { kind: desktop::PREEDIT, .. };
    let records = [desktop::Mark { 0, 0, 4, 1, 0 }];
    assert(batch.capture_marks([mark, text], records, "😀", true));
    assert(batch.capture_marks([text, mark], records, "1234", true));
    assert(batch.capture_marks([text], [], "", false));
    assert(batch.events.len == 6 && batch.marks.len == 3 && batch.events[3].codepoint == 1 && batch.events[4].codepoint == 2);
    var data: u8[>..] = [];
    for v in [100, 100, 1] { binary::write_f32le(data, v); }
    data.push(1);
    windows::put(data, batch.events.len);
    binary::write_i64le(data, 0);
    data.push(0);
    windows::put(data, 1);
    let events = data.len;
    for e in batch.events { windows::write_event(data, e); }
    windows::put(data, 4);
    windows::put(data, 2);
    let payload = data.len;
    batch.write_marks(data);
    batch.reset_batch();
    var s = windows::Surface { .. };
    for i in data.len { assert(!s.decode_frame(data[..i])); }
    assert(s.decode_frame(data) && s.marks.len == 3 && s.mark_bytes == "😀1234");
    assert(s.marks[1].before == 3 && s.marks[1].start == 4 && s.marks[1].end == 8);
    assert(s.marks[2].start == s.marks[2].end && s.menu_events[0].before == 4);
    for offset in [events + 24, events + 3 * 38 + 24, payload, payload + 4, payload + 11, payload + 12] {
        let old = data[offset];
        data[offset] = 254;
        assert(!s.decode_frame(data));
        data[offset] = old;
    }
    data[events + 3 * 38 + 24] = 0;
    assert(!s.decode_frame(data));
    data[events + 3 * 38 + 24] = 1;
    data.push(0);
    assert(!s.decode_frame(data));
    assert(!windows::valid_mark("😀", 2, 0) && !windows::valid_mark("a", -1, 1));
    assert(!windows::valid_mark("a", 1, 1) && !windows::valid_mark("a", 0, -2));
    for i in windows::MAX_MARKS { assert(batch.append_mark("", 0, 0)); }
    assert(!batch.append_mark("", 0, 0));
    batch.reset_batch();
    batch.bytes.resize(windows::MAX_MARK_BYTES, 0);
    assert(!batch.append_mark("!", 0, 0));
    print(data.len - 1, " truncated reports, mark order, UTF-8, scalar ranges and limits passed");
}

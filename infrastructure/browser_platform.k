namespace browser;
import base64;
import math;
import std;

// Bounded browser host <-> WASM platform bridge covering viewport/DPI,
// appearance, reduced motion, IME composition, monotonic clipboard, OS file
// drop, multi-touch gesture routing, and CSS cursor / candidate-rect output.
root struct Platform {
    viewport:       kgpui::Rect,
    scale:          f32,
    appearance:     kgpui::WindowAppearance,
    reduced_motion: bool,
    focused:        bool,
    cursor:         kgpui::CursorStyle,
    ime_active:     bool,
    ime_field:      i64,
    clipboard_seq:  i64,
    clipboard_text: u8[>..<],
    files:          kgpui::FileDrag,
    file_names:     u8[>..<],
    file_starts:    i64[>..<],
    file_ends:      i64[>..<],
}

fn init_platform(p: Platform&, width: f32, height: f32, scale: f32 = 1) -> bool {
    if !is_finite(width) || !is_finite(height) || !is_finite(scale) ||
        width < 1 || width > 16384 || height < 1 || height > 16384 ||
        scale < 0.25 || scale > 8 { return false; }
    p.viewport = kgpui::Rect { 0, 0, width, height };
    p.scale = scale;
    p.focused = true;
    true
}

fn set_viewport(p: Platform&, width: f32, height: f32, scale: f32) -> bool {
    if !is_finite(width) || !is_finite(height) || !is_finite(scale) ||
        width < 1 || width > 16384 || height < 1 || height > 16384 ||
        scale < 0.25 || scale > 8 { return false; }
    p.viewport = kgpui::Rect { 0, 0, width, height };
    p.scale = scale;
    true
}

fn physical_width(p: Platform&) -> i64 {
    let raw = floor(p.viewport.w * p.scale + 0.5) as i64;
    if raw < 1 { 1 } else { raw }
}

fn physical_height(p: Platform&) -> i64 {
    let raw = floor(p.viewport.h * p.scale + 0.5) as i64;
    if raw < 1 { 1 } else { raw }
}

fn set_appearance(p: Platform&, dark: bool) {
    p.appearance = if dark { kgpui::WindowAppearance.Dark } else { kgpui::WindowAppearance.Light };
}

fn set_reduced_motion(p: Platform&, reduced: bool) {
    p.reduced_motion = reduced;
}

// Blurring the host surface cancels any active IME composition and clears
// active touch contacts so no stale preedit or pointer capture leaks across focus.
fn set_focus(p: Platform&, focused: bool, touches: kgpui::Touches&, state: kgpui::State&, editor: kgpui::Editor&) {
    p.focused = focused;
    if !focused {
        touches.clear_touches(state);
        if p.ime_active {
            editor.cancel_composition();
            p.ime_active = false;
            p.ime_field = 0;
        }
    }
}

// Cancel any stale IME composition if the focused field changes.
fn sync_ime_focus(p: Platform&, current_focus: i64, editor: kgpui::Editor&) {
    if p.ime_active && (!p.focused || current_focus != p.ime_field) {
        editor.cancel_composition();
        p.ime_active = false;
        p.ime_field = 0;
    }
}

fn ime_start(p: Platform&, field_id: i64, current_focus: i64, editor: kgpui::Editor&) -> bool {
    p.sync_ime_focus(current_focus, editor);
    if !p.focused || field_id <= 0 || field_id != current_focus { return false; }
    p.ime_active = true;
    p.ime_field = field_id;
    true
}

fn ime_preedit(p: Platform&, field_id: i64, current_focus: i64, text: const u8[:], editor: kgpui::Editor&) -> bool {
    p.sync_ime_focus(current_focus, editor);
    if !p.ime_active || field_id != p.ime_field || field_id != current_focus || text.len > 65536 { return false; }
    editor.replace_and_mark(text)
}

fn ime_commit(p: Platform&, field_id: i64, current_focus: i64, text: const u8[:], editor: kgpui::Editor&) -> bool {
    p.sync_ime_focus(current_focus, editor);
    if !p.ime_active || field_id != p.ime_field || field_id != current_focus || text.len > 65536 { return false; }
    let ok = editor.replace_text_in_range(text);
    p.ime_active = false;
    p.ime_field = 0;
    ok
}

fn ime_cancel(p: Platform&, editor: kgpui::Editor&) -> bool {
    if !p.ime_active { return false; }
    editor.cancel_composition();
    p.ime_active = false;
    p.ime_field = 0;
    true
}

// Accept async host clipboard reads only when strictly newer than the last
// acknowledged sequence number, preventing stale reads from overwriting writes.
fn receive_clipboard(p: Platform&, seq: i64, text: const u8[:]) -> bool {
    if seq <= p.clipboard_seq || text.len > 1048576 || !kgpui::valid_utf8(text) { return false; }
    p.clipboard_seq = seq;
    p.clipboard_text.clear();
    p.clipboard_text.append(text);
    true
}

fn write_clipboard(p: Platform&, text: const u8[:]) -> bool {
    if p.clipboard_seq == 9223372036854775807 || text.len > 1048576 || !kgpui::valid_utf8(text) { return false; }
    p.clipboard_seq++;
    p.clipboard_text.clear();
    p.clipboard_text.append(text);
    emit_clipboard(text);
    true
}

fn file_enter(p: Platform&, x: f32, y: f32, target: i64) -> bool {
    p.files.enter_files(kgpui::Point { x, y }, target)
}

fn file_move(p: Platform&, x: f32, y: f32, target: i64) -> bool {
    if !p.files.active { return false; }
    p.files.track_files(p.files.serial, kgpui::Point { x, y }, target)
}

fn file_drop_begin(p: Platform&, x: f32, y: f32, target: i64) -> bool {
    if !p.files.active { return false; }
    if !p.files.submit_files(p.files.serial, kgpui::Point { x, y }, target) { return false; }
    p.file_names.clear();
    p.file_starts.clear();
    p.file_ends.clear();
    true
}

fn file_drop_push(p: Platform&, name: const u8[:]) -> bool {
    if !p.files.submitted || p.file_starts.len >= 256 || name.len == 0 ||
        name.len > 1048576 - p.file_names.len || !kgpui::valid_utf8(name) { return false; }
    let start = p.file_names.len;
    p.file_names.append(name);
    p.file_starts.push(start);
    p.file_ends.push(p.file_names.len);
    true
}

fn file_drop_finish(p: Platform&) -> i64 {
    if !p.files.active { return 0; }
    let count = p.file_starts.len;
    let _ = p.files.exit_files(p.files.serial);
    count
}

fn file_leave(p: Platform&) -> bool {
    if !p.files.active { return false; }
    p.file_names.clear();
    p.file_starts.clear();
    p.file_ends.clear();
    p.files.exit_files(p.files.serial)
}

fn file_name_at(p: Platform&, index: i64) -> const u8[:] {
    if index < 0 || index >= p.file_starts.len { return ""; }
    p.file_names[p.file_starts[index]..p.file_ends[index]]
}

fn touch_event(touches: kgpui::Touches&, tree: kgpui::Tree&, state: kgpui::State&, phase: kgpui::TouchPhase, finger: u64, x: f32, y: f32) -> kgpui::TouchChange {
    touches.touch(tree, state, phase, kgpui::Contact { 1, finger, x, y })
}

// Clamp the IME candidate rect inside the viewport before emitting it to the host.
fn clamp_ime_rect(caret: kgpui::Rect, viewport: kgpui::Rect) -> kgpui::Rect {
    let vw = if is_finite(viewport.w) && viewport.w > 0 { viewport.w } else { 0 };
    let vh = if is_finite(viewport.h) && viewport.h > 0 { viewport.h } else { 0 };
    var rx = if is_finite(caret.x) { caret.x } else { 0 };
    var ry = if is_finite(caret.y) { caret.y } else { 0 };
    var rw = if is_finite(caret.w) && caret.w > 0 { caret.w } else { 0 };
    var rh = if is_finite(caret.h) && caret.h > 0 { caret.h } else { 0 };
    if rx < 0 { rx = 0; }
    if rx > vw { rx = vw; }
    if ry < 0 { ry = 0; }
    if ry > vh { ry = vh; }
    if rw > vw - rx { rw = vw - rx; }
    if rh > vh - ry { rh = vh - ry; }
    kgpui::Rect { rx, ry, rw, rh }
}

fn emit_cursor(style: kgpui::CursorStyle) {
    print("cursor ", kgpui::css_cursor(style));
}

fn emit_ime_rect(caret: kgpui::Rect, viewport: kgpui::Rect) {
    let r = clamp_ime_rect(caret, viewport);
    print("ime_rect ", r.x, " ", r.y, " ", r.w, " ", r.h);
}

fn emit_clipboard(text: const u8[:]) {
    if text.len == 0 { print("clipboard -"); }
    else { print("clipboard ", encode(text)); }
}

fn emit_title(title: const u8[:]) {
    if title.len == 0 { print("title -"); }
    else { print("title ", encode(title)); }
}

// Decode a browser base64 field ("-" represents the empty string).
fn decode_field(field: const u8[:], out: u8[>..<]&) -> bool {
    out.clear();
    if field == "-" { return true; }
    if field.len > 1398200 { return false; }
    var buf: u8[>..] = [];
    if !base64::decode(buf, field) || !kgpui::valid_utf8(buf) { return false; }
    out.append(buf);
    true
}

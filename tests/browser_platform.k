import kgpui from "..";
import kgpui.browser;
import std;

fn main() {
    var p = browser::Platform { .. };
    var touches = kgpui::Touches { .. };
    var state = kgpui::State { focus: 11, .. };
    var tree = kgpui::Tree { .. };
    var editor = kgpui::Editor { .. };
    assert(editor.load_text("Hello "));
    assert(editor.select_range(6, 6));

    // 1. Viewport + HiDPI scale validation
    assert(!p.init_platform(0, 100, 1));
    assert(!p.init_platform(400, 260, 0.1));
    assert(!p.init_platform(400, 260, 9.0));
    assert(p.init_platform(400, 260, 2.0));
    assert(p.physical_width() == 800 && p.physical_height() == 520);
    assert(!p.set_viewport(0, 200, 1) && !p.set_viewport(400, 200, 10));
    assert(p.set_viewport(480, 300, 1.5) && p.physical_width() == 720 && p.physical_height() == 450);
    assert(p.set_viewport(400, 260, 2.0));
    p.set_appearance(true);
    assert(p.appearance == kgpui::WindowAppearance.Dark);
    p.set_appearance(false);
    assert(p.appearance == kgpui::WindowAppearance.Light);
    p.set_reduced_motion(true);
    assert(p.reduced_motion);
    p.set_reduced_motion(false);
    assert(!p.reduced_motion);

    // 2. IME composition lifecycle + cross-field & blur isolation
    assert(!p.ime_start(12, 11, editor));
    assert(p.ime_start(11, 11, editor));
    assert(p.ime_preedit(11, 11, "zhong", editor) && editor.composing);
    assert(!p.ime_commit(12, 12, "bad", editor));
    // Cross-field sync cancelled active preedit without mutating committed text
    assert(!editor.composing && !p.ime_active && editor.text == "Hello ");

    assert(p.ime_start(11, 11, editor));
    assert(p.ime_preedit(11, 11, "zhong", editor));
    assert(p.ime_commit(11, 11, "中文", editor));
    assert(!editor.composing && !p.ime_active && editor.text == "Hello 中文");

    assert(!p.ime_cancel(editor));
    assert(p.ime_start(11, 11, editor));
    assert(p.ime_preedit(11, 11, "cancelme", editor) && editor.composing);
    assert(p.ime_cancel(editor) && !p.ime_active && !editor.composing && editor.text == "Hello 中文");
    // Blur cancels active composition cleanly
    assert(p.ime_start(11, 11, editor));
    assert(p.ime_preedit(11, 11, "wip", editor));
    p.set_focus(false, touches, state, editor);
    assert(!p.focused && !p.ime_active && !editor.composing && editor.text == "Hello 中文");
    p.set_focus(true, touches, state, editor);

    // 3. Monotonic clipboard sequence guard
    assert(p.receive_clipboard(1, "from-host") && p.clipboard_seq == 1 && p.clipboard_text == "from-host");
    assert(!p.receive_clipboard(1, "stale"));
    assert(p.write_clipboard("from-wasm") && p.clipboard_seq == 2 && p.clipboard_text == "from-wasm");
    assert(!p.receive_clipboard(2, "stale-race") && p.clipboard_text == "from-wasm");
    assert(p.receive_clipboard(3, "newer-host") && p.clipboard_text == "newer-host");

    // 4. OS File Drop lifecycle + UTF-8 & bounds checks
    assert(p.file_enter(20, 30, 12));
    assert(p.file_move(40, 50, 12));
    assert(p.file_drop_begin(40, 50, 12));
    assert(p.file_drop_push("report.pdf"));
    assert(p.file_drop_push("设计稿.png"));
    assert(!p.file_drop_push(""));
    assert(p.file_drop_finish() == 2);
    assert(p.file_name_at(0) == "report.pdf" && p.file_name_at(1) == "设计稿.png" && p.file_name_at(-1) == "" && p.file_name_at(2) == "");
    assert(!p.files.active && !p.file_move(1, 2, 12) && !p.file_drop_begin(1, 2, 12) && p.file_drop_finish() == 0 && !p.file_leave());
    assert(p.file_enter(10, 10, 12) && p.file_leave() && !p.files.active);

    // 5. Multi-touch 2-finger pinch & rotate via kgpui::Touches
    var c1 = browser::touch_event(touches, tree, state, kgpui::TouchPhase.Begin, 10, 80, 40);
    var c2 = browser::touch_event(touches, tree, state, kgpui::TouchPhase.Begin, 11, 120, 40);
    assert(c1.accepted && c2.accepted && c2.count == 2);
    var pinch = browser::touch_event(touches, tree, state, kgpui::TouchPhase.Move, 11, 160, 40);
    assert(pinch.accepted && pinch.scale > 1.99 && pinch.scale < 2.01);
    var rot = browser::touch_event(touches, tree, state, kgpui::TouchPhase.Move, 11, 80, 120);
    assert(rot.accepted && rot.rotation > 1.56 && rot.rotation < 1.58);
    let _ = browser::touch_event(touches, tree, state, kgpui::TouchPhase.Cancel, 10, -1, -1);
    let _ = browser::touch_event(touches, tree, state, kgpui::TouchPhase.Cancel, 11, -1, -1);
    assert(touches.points.len == 0);

    // 6. IME candidate rect clamping & host command emitters
    let clamped = browser::clamp_ime_rect(kgpui::Rect { -10, 250, 500, 40 }, p.viewport);
    assert(clamped.x == 0 && clamped.y == 250 && clamped.w == 400 && clamped.h == 10);
    let clamped_hi = browser::clamp_ime_rect(kgpui::Rect { 999, 999, -5, -5 }, p.viewport);
    assert(clamped_hi.x == 400 && clamped_hi.y == 260 && clamped_hi.w == 0 && clamped_hi.h == 0);
    browser::emit_cursor(kgpui::CursorStyle.PointingHand);
    browser::emit_ime_rect(kgpui::Rect { 10, 20, 2, 18 }, p.viewport);
    browser::emit_clipboard("");
    browser::emit_title("");
    browser::emit_title("kgpui");

    // 7. Base64 field decode helper
    var dec: u8[>..<] = [];
    assert(browser::decode_field("-", dec) && dec.len == 0);
    assert(browser::decode_field(browser::encode("你好 WASM"), dec) && dec == "你好 WASM");
    assert(!browser::decode_field("!!!!", dec));
}

import kgpui from "..";
import kgpui.desktop;
import kgpui.macos_windows;
import gfx;
import ffi;
import std;

var board_ptr: u64 = 0;
var sequence:  u64 = 10;
var operation: u64 = 1;
var point = macos::NativePoint { .. };

export raw "kgpui_test_drag_info" fn info_value(obj: u64, sel: u64) -> u64 {
    if sel == macos::selector("draggingSequenceNumber") { return sequence; }
    if sel == macos::selector("draggingSourceOperationMask") { return operation; }
    board_ptr
}
export raw "kgpui_test_drag_point" fn info_point(obj: u64, sel: u64) -> macos::NativePoint {
    point
}
// Stand in for the system drag loop without moving the actual pointer.
export raw "kgpui_test_begin_session" fn begin_session(obj: u64, cmd: u64, items: u64, event: u64, source: u64) -> u64 {
    if macos::get(items, "count") != 2 || macos::get(event, "type") != 1 || source != macos::drop_view { return 0; }
    obj
}
fn sender() -> u64 {
    let lib = ffi::dlopen("/usr/lib/libobjc.A.dylib");
    defer ffi::dlclose(lib);
    let alloc = ffi::dlsym(lib, "objc_allocateClassPair");
    let register = ffi::dlsym(lib, "objc_registerClassPair");
    let add = ffi::dlsym(lib, "class_addMethod");
    let t = macos::allocate_class(alloc, macos::cls("NSObject"), ffi::slice_ptr("KGPUITestDraggingInfo\0"), 0);
    assert(t != 0);
    for name in ["draggingSequenceNumber", "draggingSourceOperationMask"] {
        assert(macos::add_method(add, t, macos::selector(name), c_fn_ptr(info_value), ffi::slice_ptr("Q@:\0")) != 0);
    }
    assert(macos::add_method(add, t, macos::selector("draggingPasteboard"), c_fn_ptr(info_value), ffi::slice_ptr("@@:\0")) != 0);
    assert(macos::add_method(add, t, macos::selector("draggingLocation"), c_fn_ptr(info_point), ffi::slice_ptr("{CGPoint=dd}@:\0")) != 0);
    assert(macos::add_method(add, t, macos::selector("beginDraggingSessionWithItems:event:source:"), c_fn_ptr(begin_session), ffi::slice_ptr("@@:@@@\0")) != 0);
    macos::class_operation(register, t);
    macos::get(macos::get(t, "new"), "autorelease")
}
fn move(view: u64, x: f64, y: f64) {
    let bounds = macos::ax_rect(macos::system.msg_stret, view, macos::selector("bounds"));
    let local = macos::NativePoint { x * bounds.w / 200, bounds.h - y * bounds.h / 120 };
    point = macos::convert_location(macos::system.msg, view, macos::selector("convertPoint:toView:"), local, 0);
}
fn submit(view: u64, info: u64) -> bool {
    macos::flag1(macos::system.msg, view, macos::selector("performDragOperation:"), info) != 0
}
extern ptr fn test_mouse(fp: u64, cls: u64, cmd: u64, kind: u64, p: macos::NativePoint, flags: u64, time: f64, window: i64, context: u64, number: i64, clicks: i64, pressure: f32) -> u64;
extern ptr fn test_end(fp: u64, obj: u64, sel: u64, session: u64, p: macos::NativePoint, operation: u64);

fn mouse(view: u64, kind: u64) -> u64 {
    let number = macos::get(macos::get(view, "window"), "windowNumber") as! i64;
    let cmd = macos::selector("mouseEventWithType:location:modifierFlags:timestamp:windowNumber:context:eventNumber:clickCount:pressure:");
    test_mouse(macos::system.msg, macos::cls("NSEvent"), cmd, kind, point, 0, 1, number, 0, 1, 1, 1)
}
fn single_window() {
    var host = desktop::Host { .. };
    var images = desktop::Images { .. };
    assert(host.open("Drop files", 200, 120, false, true));
    defer host.close(images);
    var board = macos::Pasteboard { .. };
    assert(board.open(macos::BoardKind.Private));
    defer board.close();
    let pool = macos::pool_push(macos::system.push);
    defer macos::pool_pop(macos::system.pop, pool);
    var paths = kgpui::ClipboardItem { .. };
    assert(paths.add_entry(kgpui::ClipboardKind.Path, "/tmp/示例 #1.txt"));
    assert(paths.add_entry(kgpui::ClipboardKind.Path, "/tmp/😀.png") && board.write_item(paths));
    board_ptr = board.native();
    let info = sender();
    var drag = macos::FileDropHost { .. };
    var other = macos::FileDropHost { .. };
    let targets = [kgpui::Target { 42, kgpui::Rect { 0, 0, 120, 80 }, false, true },
                   kgpui::Target { 55, kgpui::Rect { 50, 0, 20, 80 }, false, false }];
    let viewport = kgpui::Rect { 0, 0, 200, 120 };
    assert(drag.install(viewport, targets) && !other.install(viewport, targets));
    defer drag.close();
    let v = drag.view;
    assert(macos::has_type(macos::get(v, "registeredDraggedTypes"), "public.file-url"));
    var events = kgpui::FileDrops { .. };
    var files = kgpui::ClipboardItem { .. };
    move(v, 20, 25);
    assert(macos::call(v, "draggingEntered:", info) == 1);
    assert(drag.drain(events) == 1 && events.events[0].phase == kgpui::FileDropPhase.Entered);
    assert(events.events[0].position.x == 20 && events.events[0].position.y == 25);
    assert(events.copy_drop_paths(0, files) && files.entries.len == 2 && files.bytes == paths.bytes);
    move(v, 60, 25);
    assert(macos::call(v, "draggingUpdated:", info) == 0);
    move(v, 100, 50);
    assert(macos::call(v, "draggingUpdated:", info) == 1);
    assert(submit(v, info) && !submit(v, info));
    macos::set_value(v, "concludeDragOperation:", info);
    assert(drag.drain(events) == 4 && events.events[0].target == 0 && events.events[1].target == 42);
    assert(events.events[3].phase == kgpui::FileDropPhase.Exited);
    assert(events.events[2].result == kgpui::FileDropResult.Copy);
    let action = events.take_drop(2, targets, files);
    assert(action == 42 && files.bytes == paths.bytes && events.take_drop(2, targets, files) == 0);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    assert(host.begin_frame(tree, []));
    var scene = kgpui::Scene { .. };
    scene.draw(host.viewport, host.viewport, kgpui::gray(action as u8), kgpui::Paint.Fill { 0 });
    assert(host.finish_frame(scene, images));
    let pixels = gfx::read_pixels(gfx::screen());
    assert(pixels[0] == 42);
    assert(drag.drain(events) == 0);
    // Reject stale callbacks, changed paths, disappearing targets and a
    // move-only operation from an external source.
    sequence++;
    assert(macos::call(v, "draggingEntered:", info) == 1);
    sequence++;
    assert(!submit(v, info));
    macos::set_value(v, "draggingExited:", info);
    sequence--;
    assert(drag.install(viewport, []) && !submit(v, info));
    assert(drag.drain(events) == 2 && events.events[1].phase == kgpui::FileDropPhase.Exited);
    assert(drag.install(viewport, targets));
    operation = 16;
    assert(macos::call(v, "draggingEntered:", info) == 0);
    operation = 1;
    assert(macos::call(v, "draggingEntered:", info) == 1);
    var replacement = kgpui::ClipboardItem { .. };
    assert(replacement.add_entry(kgpui::ClipboardKind.Path, "/tmp/changed") && board.write_item(replacement));
    assert(!submit(v, info) && drag.drain(events) == 2 && events.events[1].phase == kgpui::FileDropPhase.Exited);
    assert(macos::call(v, "draggingEntered:", info) == 1);
    macos::set_value(v, "draggingExited:", info);
    assert(!submit(v, info) && drag.drain(events) == 2);
    replacement.reset_clipboard();
    assert(replacement.add_entry(kgpui::ClipboardKind.Text, "/not-a-path") && board.write_item(replacement));
    assert(macos::call(v, "draggingEntered:", info) == 0 && drag.drain(events) == 0);
    assert(!drag.start_external_drag(paths) && macos::drag_items(replacement, point) == 0);
    let items = macos::drag_items(paths, point);
    assert(macos::get(items, "count") == 2);
    let first = macos::get(items, "firstObject");
    let url = macos::get(first, "item");
    assert(ffi::cstr(macos::get(macos::get(url, "path"), "UTF8String")) == "/tmp/示例 #1.txt");
    let icon = macos::ax_rect(macos::system.msg_stret, first, macos::selector("draggingFrame"));
    assert(icon.w == 32 && icon.h == 32 && icon.x == point.x - 16);
    assert(gfx::inject_focus(true) && gfx::frame());
    let down = mouse(v, 1);
    let up = mouse(v, 2);
    assert(down != 0 && up != 0);
    macos::set_value(v, "mouseDown:", down);
    assert(macos::source_event == down);
    macos::set_value(v, "mouseUp:", up);
    assert(macos::source_event == 0 && gfx::frame());
    var clicks = 0;
    for event in gfx::events() {
        if event.kind == gfx::EVENT_MOUSE_BUTTON && event.button == gfx::MOUSE_LEFT {
            assert(event.down == (clicks == 0));
            clicks++;
        }
    }
    assert(clicks == 2);
    let mask = macos::selector("draggingSession:sourceOperationMaskForDraggingContext:");
    assert(macos::send2(macos::system.msg, v, mask, info, 0) == 1);
    macos::set_value(v, "mouseDown:", down);
    for i in 0..kgpui::DROP_EVENT_LIMIT - 1 {
        macos::drop_queue.events.push(kgpui::FileDropEvent { .. });
    }
    assert(!macos::begin_file_session(info, items, true));
    assert(drag.drain(events) == kgpui::DROP_EVENT_LIMIT - 1);
    assert(macos::begin_file_session(info, items, true) && !macos::begin_file_session(info, items, true));
    macos::set_value(v, "mouseUp:", up);
    assert(macos::send2(macos::system.msg, v, mask, info, 0) == 1);
    assert(macos::send2(macos::system.msg, v, mask, info, 1) == 17);
    let end = macos::selector("draggingSession:endedAtPoint:operation:");
    test_end(macos::system.msg, v, end, info, point, 1);
    test_end(macos::system.msg, v, end, info, point, 1);
    assert(drag.drain(events) == 1 && events.events[0].phase == kgpui::FileDropPhase.Ended && events.events[0].result == kgpui::FileDropResult.Copy);
    let cleared = macos::get(board_ptr, "clearContents");
    let names = macos::call(macos::cls("NSArray"), "arrayWithObject:", macos::string("/tmp/Legacy A"));
    assert(macos::flag2(macos::system.msg, board_ptr, macos::selector("setPropertyList:forType:"), names, macos::string("NSFilenamesPboardType")) != 0);
    assert(macos::read_drop_files(board_ptr, files) && files.bytes == "/tmp/Legacy A");
    let retained = macos::get(v, "retain");
    drag.close();
    assert(macos::get(retained, "superview") == 0 && macos::call(retained, "draggingEntered:", info) == 0);
    macos::notify0(macos::system.msg, retained, macos::selector("release"));
    print("AppKit drag callbacks, path ownership, stale drops, native writers and GPU delivery passed");
}

// Inject through AppKit in the child after installation. The library's
// normal window protocol carries the resulting events back to the parent.
fn inject_drop(view: u64) {
    var board = macos::Pasteboard { .. };
    assert(board.open(macos::BoardKind.Private));
    defer board.close();
    let pool = macos::pool_push(macos::system.push);
    defer macos::pool_pop(macos::system.pop, pool);
    let path = if macos::drop_targets[0].bounds.w == 100 { "/tmp/窗口 A" } else { "/tmp/窗口 B" };
    var item = kgpui::ClipboardItem { .. };
    assert(item.add_entry(kgpui::ClipboardKind.Path, path));
    assert(item.add_entry(kgpui::ClipboardKind.Path, "/tmp/😀") && board.write_item(item));
    board_ptr = board.native();
    let info = sender();
    move(view, 20, 20);
    assert(macos::call(view, "draggingEntered:", info) == 1);
    move(view, 30, 30);
    assert(macos::call(view, "draggingUpdated:", info) == 1 && submit(view, info));
    macos::set_value(view, "concludeDragOperation:", info);
}
fn deliver(s: windows::Surface&, app: kgpui::App<bool>&, tree: kgpui::Tree&, zones: const kgpui::Target[:], expected: const u8[:], color: u8) {
    assert(s.begin_frame(app, tree, []));
    var batch = kgpui::FileDrops { .. };
    var files = kgpui::ClipboardItem { .. };
    assert(s.drain_file_drops(app, batch) == 4);
    assert(batch.events[1].phase == kgpui::FileDropPhase.Pending && batch.events[2].result == kgpui::FileDropResult.Copy);
    assert(batch.take_drop(2, zones, files) == zones[0].id && files.entries.len == 2);
    assert(files.bytes[..files.entries[0].end] == expected && files.bytes[files.entries[1].start..] == "/tmp/😀");
    assert(batch.take_drop(2, zones, files) == 0 && s.drain_file_drops(app, batch) == 0);
    assert(!s.start_external_drag(app, files));
    var scene = kgpui::Scene { .. };
    scene.draw(s.viewport, s.viewport, kgpui::gray(color), kgpui::Paint.Fill { 0 });
    assert(s.finish_frame(app, scene));
    var pixels: u8[>..] = [];
    assert(s.read_pixels(pixels) && pixels[0] == color);
}
fn main() {
    if windows::is_child() {
        var host = macos::FileDropHost { .. };
        windows::run_child(desktop::Fonts { faces: [], .. }) { kind, bar, index, commands, batch =>
            if kind == windows::POLL_INPUT { batch.capture_plain() }
            else {
                let ok = macos_windows::handle_files(host, kind, batch);
                if ok && kind == windows::INSTALL_FILES { inject_drop(host.view); }
                ok
            }
        }
        return;
    }
    var app = kgpui::App<bool> { .. };
    var a = windows::Surface { .. };
    var b = windows::Surface { .. };
    assert(a.open(app, 1, "Drop A", 200, 120, true));
    defer a.close(app);
    assert(b.open(app, 1, "Drop B", 200, 120, true));
    defer b.close(app);
    var tree = kgpui::Tree { .. };
    let root = tree.add(-1, 1, kgpui::Style { .. });
    let id = 4294967340;
    let left = [kgpui::Target { id, kgpui::Rect { 0, 0, 100, 100 }, false, true }];
    let right = [kgpui::Target { id, kgpui::Rect { 0, 0, 110, 100 }, false, true }];
    assert(a.install_file_drops(app, left) && b.install_file_drops(app, right));
    deliver(b, app, tree, right, "/tmp/窗口 B", 80);
    deliver(a, app, tree, left, "/tmp/窗口 A", 120);
    assert(a.remove_file_drops(app) && !a.remove_file_drops(app));
    b.close(app);
    assert(!b.install_file_drops(app, right) && !b.accepts_files);
    assert(b.open(app, 1, "Replacement", 200, 120, true));
    assert(b.install_file_drops(app, right) && b.begin_frame(app, tree, []));
    assert(b.drop_events.len == 4);
    b.close(app);
    var stale = kgpui::FileDrops { .. };
    assert(b.drain_file_drops(app, stale) == 0 && b.drop_bytes.len == 0);
    a.close(app);
    print("Window file drops, independent paths, duplicate delivery, GPU and slot reuse passed");
    single_window();
}

import kgpui from "..";
import std;
fn main() {
    var d = kgpui::FileDrag { .. };
    var batch = kgpui::FileDrops { .. };
    var paths = kgpui::ClipboardItem { .. };
    var out = kgpui::ClipboardItem { .. };
    let targets = [kgpui::Target { 1, kgpui::Rect { 0, 0, 100, 100 }, false, true },
                   kgpui::Target { 2, kgpui::Rect { 20, 20, 20, 20 }, false, false }];
    let pos = kgpui::Point { 10, 10 };
    let blocked = kgpui::Point { 25, 25 };
    assert(d.enter_files(pos, 1) && !d.enter_files(pos, 2));
    assert(!batch.record_drop(d, kgpui::FileDropPhase.Entered, paths));
    assert(paths.add_entry(kgpui::ClipboardKind.Path, "/tmp/中文 a") && paths.add_entry(kgpui::ClipboardKind.Path, "/tmp/b"));
    assert(batch.record_drop(d, kgpui::FileDropPhase.Entered, paths) && batch.copy_drop_paths(0, out) && out.bytes == paths.bytes);
    assert(batch.take_drop(0, targets, out) == 0);
    assert(d.track_files(1, blocked, kgpui::drop_target(targets, 25, 25)) && d.over == 0 && !d.submit_files(1, pos, 1));
    assert(d.track_files(1, pos, 1) && batch.record_drop(d, kgpui::FileDropPhase.Pending, paths));
    assert(d.track_files(1, kgpui::Point { 9, 9 }, 1) && batch.record_drop(d, kgpui::FileDropPhase.Pending, paths));
    assert(batch.events.len == 2 && batch.events[1].position.x == 9);
    assert(d.submit_files(1, pos, 1) && !d.submit_files(1, pos, 1) && !d.track_files(1, pos, 2));
    assert(batch.record_drop(d, kgpui::FileDropPhase.Submit, paths));
    assert(d.exit_files(1) && d.enter_files(pos, 1) && !d.exit_files(1) && !d.submit_files(1, pos, 1));
    assert(d.submit_files(2, pos, 1) && batch.record_drop(d, kgpui::FileDropPhase.Submit, paths));
    paths.reset_clipboard();
    assert(batch.take_drop(2, targets, out) == 1 && out.entries.len == 2 && batch.take_drop(2, targets, out) == 0);
    assert(batch.take_drop(3, [], out) == 0 && batch.take_drop(3, targets, out) == 0);
    print("Drop lifecycle, path ownership, hover coalescing, stale targets and consumption passed");
}

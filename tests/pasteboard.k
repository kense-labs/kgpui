import kgpui from "..";
import kgpui.macos;
import std;
import os;
import base64;
import binary;

fn hashes() {
    // SeaHasher::new(), Hash::hash(str), finish(), seahash 4.1.0.
    assert(macos::text_hash("") == 0x6b42fbfaa766ab0b);
    assert(macos::text_hash("hello") == 0xaf0eb0015d69dbbd);
    assert(macos::text_hash("hello世界") == 0x9ec3997ec152ec9b);
    assert(macos::text_hash("👩‍💻é") == 0xaa93de75366865e8);
    assert(macos::text_hash("1234567") == 0x68e9a30257853e38);
    assert(macos::text_hash("12345678") == 0x5cd07769d8c03ff6);
    assert(macos::text_hash("123456789") == 0xcb5511a135e6147b);
    assert(macos::text_hash("01234567890123456789012345678901") == 0x66e99f742733d9c3);
}
fn legacy(board: macos::Pasteboard&) {
    let token = macos::pool_push(macos::system.push);
    defer macos::pool_pop(macos::system.pop, token);
    let pb = board.native();
    var hash: u8[>..] = [];
    var out:  u8[>..] = [];
    assert(macos::fetch(pb, "zed-text-hash", hash) && hash.len == 8 && binary::u64be(hash, 0) == 0x9ec3997ec152ec9b);
    assert(macos::fetch(pb, "zed-metadata", out) && out == "metadata");
    let cleared = macos::get(pb, "clearContents");
    assert(macos::put_data(pb, "public.utf8-plain-text", "hello世界"));
    assert(macos::put_data(pb, "zed-text-hash", hash) && macos::put_data(pb, "zed-metadata", "legacy"));
    var read = kgpui::ClipboardItem { .. };
    assert(board.read_item(read) && read.clipboard_metadata(out) && out == "legacy");
    assert(macos::put_data(pb, "public.utf8-plain-text", "changed"));
    assert(board.read_item(read) && !read.clipboard_metadata(out) && read.bytes == "changed");
}
fn peer() {
    assert(macos::load_appkit());
    var other = macos::Pasteboard { .. };
    read_stdin(other.name);
    assert(other.name.len > 0);
    defer other.close();
    var snapshot = kgpui::ClipboardItem { .. };
    assert(other.read_item(snapshot) && snapshot.entries.len == 6);
    var out: u8[>..] = [];
    assert(snapshot.clipboard_string(out) && out == "hello世界");
    let entry = snapshot.entries[1];
    assert(snapshot.bytes[entry.start..entry.end] == "/tmp/你好 #%.txt");
    assert(macos::uti(snapshot.entries[3].kind) == "public.png");
    var image = kgpui::RenderImage { .. };
    assert(macos::uti(snapshot.entries[4].kind) == "com.microsoft.ico" && snapshot.clipboard_image(4, image));
    assert(macos::uti(snapshot.entries[5].kind) == "public.pbm" && snapshot.clipboard_image(5, image) && image.pixels[2] == 56);
}
fn main() {
    let args_list = args();
    if args_list.len == 2 && args_list[1] == "--peer" { peer(); return; }
    hashes();
    var board = macos::Pasteboard { .. };
    // Opening these checks name resolution only. Never read or write them.
    assert(board.open(macos::BoardKind.Find));
    board.close();
    assert(board.open(macos::BoardKind.General));
    board.close();
    assert(board.open(macos::BoardKind.Private));
    defer board.close();
    var item = kgpui::ClipboardItem { .. };
    var read = kgpui::ClipboardItem { .. };
    assert(!board.read_item(read));
    assert(item.add_entry(kgpui::ClipboardKind.Text, "hello世界", "metadata", "<b>hello世界</b>"));
    assert(board.write_item(item) && board.read_item(read));
    assert(read.bytes == item.bytes && read.entries.len == 1);
    legacy(board);
    assert(item.add_entry(kgpui::ClipboardKind.Path, "/tmp/你好 #%.txt"));
    assert(item.add_entry(kgpui::ClipboardKind.Path, "/tmp/literal?& +.txt"));
    var png: u8[>..] = [];
    assert(base64::decode(png, "iVBORw0KGgoAAAANSUhEUgAAAB8AAAATAQAAAABAF+vvAAAAAnRSTlMAAHaTzTgAAAADSURBVHgBAc00dp0AAABnSURBVF8AoP8AVVVVVAGqAAAAAqurq6oDgCsrKwSrAAD/AKqqqqoBVQAA/wJVVVVWAwDW1tUEVQAAAABVVVVUAaoAAAACq6urqgOAKysrBKsAAP8AqqqqqgFVAAD/AlVVVVYDANbW1XrhHsR7reC0AAAAAElFTkSuQmCC"));
    assert(item.add_entry(kgpui::ClipboardKind.Png, png));
    assert(item.add_entry(kgpui::ClipboardKind.Ico, embed_file("sizes.ico")));
    assert(item.add_entry(kgpui::ClipboardKind.Pnm, "P3 1 1 255 12 34 56"));
    assert(board.write_item(item) && board.read_item(read));
    assert(read.bytes == item.bytes && read.entries.len == 6);
    if args_list.len == 2 && args_list[1] == "--cross-process" {
        let cmd = str(args_list[0], "\0--peer\0\0");
        let child = proc_spawn_ex(cmd, "", "", true, board.name, false, false);
        assert(child > 0);
        defer proc_close(child);
        assert(proc_wait(child) == 0);
        print("Second process read the named AppKit pasteboard");
    }
    let image = read.entries[3];
    assert(macos::uti(image.kind) == "public.png");
    var pixels:  u8[>..<] = [];
    var encoded: u8[>..]  = [];
    encoded.append(read.bytes[image.start..image.end]);
    let w, h, ok = kgpui::decode_png(pixels, encoded);
    assert(ok && w == 31 && h == 19);
    var out: u8[>..] = [];
    assert(!read.clipboard_metadata(out) && read.clipboard_string(out) && out == "hello世界");
    item.reset_clipboard();
    assert(item.add_entry(kgpui::ClipboardKind.Path, "relative") && !board.write_item(item));
    assert(board.read_item(read) && read.entries.len == 6);
    item.reset_clipboard();
    assert(item.add_entry(kgpui::ClipboardKind.Path, "/a b") && item.add_entry(kgpui::ClipboardKind.Path, "/c"));
    assert(board.write_item(item));
    var editor = kgpui::Editor { .. };
    assert(editor.load_text("") && board.edit_clipboard(editor, kgpui::ClipboardAction.Paste));
    assert(editor.text == "/a b/c" && editor.select_range(6, 0));
    assert(board.edit_clipboard(editor, kgpui::ClipboardAction.Cut) && editor.text.len == 0);
    assert(editor.undo() && editor.text == "/a b/c");
    board.close();
    assert(!board.edit_clipboard(editor, kgpui::ClipboardAction.Cut) && editor.text == "/a b/c");
    assert(!board.read_item(read) && read.entries.len == 6);
    print("Private AppKit board, HTML, paths, PNG decode, GPUI hashes, stale metadata and undo passed");
}

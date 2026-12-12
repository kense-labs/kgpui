import kgpui from "..";
import std;
fn main() {
    positioning(); updates(); variable();
    precision();
    var h = kgpui::Heights { .. };
    var list = kgpui::ListState { .. };
    let viewport = kgpui::Rect { 10, 20, 150, 100 };
    assert(h.reset(1000000, 20) && list.scroll_to_item_strict(50, kgpui::ScrollStrategy.Center));
    assert(list.layout_list(h, viewport) && list.view.offset == 960);
    let top = list.logical_scroll_top(h);
    assert(top.index == 48 && top.within == 0);
    var count = 0;
    list.each_row(h) { i, r, mask => assert(i == 48 + count && r.y == 20 + count * 20); count++; };
    assert(count == 5);
    assert(list.scroll_by(h, 5) && list.splice(h, 0, 0, 500000, 20));
    assert(list.logical_scroll_top(h).index == 500048 && h.runs.len < 10);
    let measured = list.remeasure_items(h, 500045, 500050) { i => 30 };
    assert(measured && list.logical_scroll_top(h).within == 5);
    print("Virtual list passed");
}

fn positioning() {
    var h = kgpui::Heights { .. };
    let v = kgpui::Rect { 0, 0, 200, 100 };
    assert(h.reset(20, 20));
    for flip in [false, true] {
        var list = kgpui::ListState { flipped: flip, .. };
        let index = if flip { 11 } else { 8 };
        assert(list.layout_list(h, v) && list.is_scrollable(h));
        assert(list.scroll_to_item(index, kgpui::ScrollStrategy.Center) && list.layout_list(h, v) && list.view.offset == 120);
        assert(list.scroll_to_item(index, kgpui::ScrollStrategy.Top) && list.layout_list(h, v) && list.view.offset == 120);
        assert(list.scroll_to_item_strict(index, kgpui::ScrollStrategy.Top, 1) && list.layout_list(h, v) && list.view.offset == 140);
        assert(list.scroll_to_item_strict(index, kgpui::ScrollStrategy.Bottom) && list.layout_list(h, v) && list.view.offset == 80);
        assert(list.scroll_to_item_strict(index, kgpui::ScrollStrategy.Center, 1) && list.layout_list(h, v) && list.view.offset == 110);
        assert(list.scroll_to_item_strict(index, kgpui::ScrollStrategy.Nearest) && list.layout_list(h, v) && list.view.offset == 110);
        assert(list.scroll_to_reveal_item(if flip { 0 } else { 19 }) && list.layout_list(h, v) && list.view.offset == 300);
        assert(list.scroll_to_reveal_item(if flip { 19 } else { 0 }) && list.layout_list(h, v) && list.view.offset == 0);
        assert(list.scroll_by(h, 7));
        let anchor = list.logical_scroll_top(h);
        assert(anchor.index == (if flip { 19 } else { 0 }) && anchor.within == 7);
        assert(list.scroll_to(h, kgpui::ListOffset { index, 5 }) && list.view.offset == 165);
        assert(list.scroll_to(h, anchor) && list.view.offset == 7);
        assert(list.scroll_to_item(30) && list.layout_list(h, v) && list.pending);
        assert(!list.scroll_to_item(-1) && !list.layout_list(h, kgpui::Rect { .. }) && list.pending);
        assert(list.scroll_by(h, 500) && !list.pending && list.is_scrolled_to_end(h));
        assert(list.item_is_above_viewport(h, index));
        assert(list.scroll_by(h, -500) && list.item_is_below_viewport(h, index));
    }
}
fn updates() {
    var list = kgpui::ListState { .. };
    var h = kgpui::Heights { .. };
    let v = kgpui::Rect { 10, 20, 160, 80 };
    assert(h.reset(10, 20) && list.layout_list(h, v));
    list.set_follow_mode(kgpui::FollowMode.Tail);
    assert(list.layout_list(h, v) && list.view.offset == 120 && list.following);
    assert(list.splice(h, 10, 0, 2, 20) && list.view.offset == 160);
    assert(list.scroll_by(h, -15) && !list.following);
    assert(list.splice(h, 12, 0, 1, 35) && list.view.offset == 145);
    assert(list.scroll_by(h, 999) && list.following && list.view.offset == 195);
    let resized = list.remeasure_items(h, 10, 13) { i => 40 };
    assert(resized && list.view.offset == 240);
    list.pause_following_tail();
    assert(list.splice(h, 13, 0, 2, 20) && list.view.offset == 240 && !list.following);
    let rejected = list.remeasure_items(h, 0, 3) { i => if i == 2 { 0 } else { 30 } };
    assert(!rejected && h.row_height(0) == 20 && list.view.offset == 240);
    assert(!list.splice(h, 9, 10, 2, 40) && h.row_count() == 15);
    list.scrollbar_drag_started();
    assert(list.set_offset_from_scrollbar(h, 140));
    assert(list.splice(h, 0, 0, 2, 20) && list.view.offset == 160);
    list.scrollbar_drag_ended();
    assert(list.splice(h, 0, 0, 1, 20) && list.view.offset == 180);
    list.scroll_to_end(h);
    assert(list.following);
    list.set_follow_mode(kgpui::FollowMode.Normal);
    assert(!list.following);
    assert(list.splice(h, 0, h.row_count(), 0, 10) && list.view.offset == 0 && !list.is_scrollable(h));
    let span = list.visible_rows(h);
    assert(span.first == 0 && span.end == 0);
    assert(list.splice(h, 0, 0, 2, 12));
    var bottom = kgpui::ListState { alignment: kgpui::ListAlignment.Bottom, .. };
    assert(bottom.layout_list(h, v));
    let r, ok = bottom.bounds_for_item(h, 0);
    assert(ok && r.y == 76);
}
fn variable() {
    var h = kgpui::Heights { .. };
    assert(h.reset(19, 20));
    for i in 19 { assert(h.measure(i, 8 + i * 2)); }
    let v = kgpui::Rect { 4, 9, 180, 65 };
    for flip in [false, true] {
        var list = kgpui::ListState { flipped: flip, .. };
        assert(list.layout_list(h, v));
        for offset in 430 {
            let moved = list.set_offset_from_scrollbar(h, offset);
            var y: f64 = 9 - list.view.offset;
            var count = 0;
            var first = -1;
            for j in 19 {
                let i = if flip { 18 - j } else { j };
                let height = h.row_height(i);
                if y + height > 9 && y < 74 {
                    if first < 0 { first = i; }
                    count++;
                }
                y += height;
            }
            var seen = 0;
            list.each_row(h) { i, r, mask =>
                assert(mask.h > 0 && i == (if flip { first - seen } else { first + seen }));
                seen++;
            };
            assert(count == seen && list.logical_scroll_top(h).index == first);
        }
    }
}
fn precision() {
    let span = kgpui::uniform_list(1000000000, 1, 17, 500000000, 0);
    assert(span.first == 500000000 && span.end == 500000017);
    let extra = kgpui::uniform_list(30, 2, 20, 8, 9223372036854775807);
    assert(extra.first == 0 && extra.end == 30);
    var h = kgpui::Heights { .. };
    var list = kgpui::ListState { .. };
    assert(h.reset(1000000000, 1));
    assert(list.scroll_to_item_strict(500000000, kgpui::ScrollStrategy.Center));
    assert(list.layout_list(h, kgpui::Rect { 0, 0, 60, 17 }));
    let visible = list.visible_rows(h);
    assert(visible.first == 499999992 && visible.end == 500000009);
}

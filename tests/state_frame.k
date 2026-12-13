import kgpui from "..";
import std;
struct Meter { value: i64 }
fn main() {
    var table = kgpui::KeyedState<Meter> { .. };
    var store = kgpui::Store<Meter> { .. };
    var handles = [kgpui::Entity<Meter> { .. }; 5];
    var builds = 0;
    var views: i64[>..<] = [];
    let outside = table.retain_state(store, 1) { key => builds++; Meter { 0 } };
    assert(outside.generation == 0);
    let invalid = table.state_frame(store, 0) { t, s => true };
    assert(!invalid);
    for step in 6 {
        let ok = table.state_frame(store, 18) { items, values =>
            let nested = items.state_frame(values, 18) { t, s => true };
            assert(!nested && !items.release_state(values));
            for i in 5 {
                if (step == 0 && i >= 3) || (step == 1 && i == 0) || (step >= 2 && i % 2 == 1) { continue; }
                let old = handles[i];
                let item = items.retain_state(values, i + 1) { id => builds++; Meter { id } };
                let again = items.retain_state(values, i + 1) { id => builds++; Meter { -1 } };
                assert(again.slot == item.slot && again.generation == item.generation);
                if values.alive(old) { assert(old.slot == item.slot && old.generation == item.generation); }
                handles[i] = item;
                assert(values.notify(item));
            }
            step != 1
        };
        assert(ok == (step != 1) && table.keys.len == 3);
        if step == 0 {
            let wrong = table.state_frame(store, 19) { t, s => true };
            assert(!wrong && table.keys.len == 3);
            let updated = store.change(handles[0]) { value => value.value += 10; };
            assert(updated);
        }
        if step == 1 {
            assert(store.alive(handles[0]) && store.alive(handles[1]) && !store.alive(handles[3]) && !store.alive(handles[4]));
            assert(builds == 5);
        }
        if step >= 2 { assert(!store.alive(handles[1]) && builds == 6); }
        let first = store.read(handles[0]);
        assert(first && first.value == 11);
        store.flush(views);
        assert(views == [18]);
        store.flush(views);
        assert(views.len == 0);
    }
    assert(store.notify(handles[0]) && table.release_state(store));
    store.flush(views);
    assert(views.len == 0 && table.keys.len == 0);
    for handle in handles { assert(!store.alive(handle)); }
    let changed = table.state_frame(store, 19) { items, values =>
        let token = items.retain_state(values, 1) { key => Meter { 3 } };
        assert(values.notify(token));
        true
    };
    store.flush(views);
    assert(changed && views == [19] && store.entries.len == 5);
    print("State frame rollback, reentry, disposal and coalesced view notifications passed");
}

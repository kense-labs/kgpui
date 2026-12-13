import kgpui from "..";
import std;
import binary;

fn main() {
    var s = kgpui::Semantics { .. };
    var state = kgpui::State { focus: 77, .. };
    var actions:  i64[>..<]                      = [];
    var edits:    kgpui::AccessibleRequest[>..<] = [];
    var requests: kgpui::AccessibleRequest[>..<] = [];
    let bounds = kgpui::Rect { 0, 0, 80, 20 };
    let up = kgpui::AccessibleAction.Increment;
    let down = kgpui::AccessibleAction.Decrement;
    let set = kgpui::AccessibleAction.Number;
    let aria = kgpui::Aria { has_number: true, has_min: true, has_max: true, has_step: true, number: 0, minimum: -1, maximum: 1, step: 0.25, .. };
    let node = kgpui::SemanticNode { id: 1, parent: -1, role: kgpui::Role.Slider, bounds: bounds, enabled: true, aria: aria, .. };
    s.begin_semantics();
    assert(s.add_semantic(node, "Slider") == 0);
    let target = kgpui::SemanticTarget { s.generation, 1 };
    let inc = kgpui::AccessibleRequest { target: target, kind: up, .. };
    let dec = kgpui::AccessibleRequest { target: target, kind: down, .. };
    let reset = kgpui::AccessibleRequest { target: target, kind: set, number: 10, .. };
    let low = kgpui::AccessibleRequest { target: target, kind: set, number: -10, .. };
    let cases = [inc, dec, reset, low];
    // Independent reference in quarter units, with saturation on each stroke.
    for n in 16384 {
        var code = n;
        var units = 0;
        edits.clear();
        requests.clear();
        for i in 7 {
            let k = code % 4;
            code /= 4;
            requests.push(cases[k]);
            if k == 0 { units = min(4, units + 1); }
            if k == 1 { units = max(-4, units - 1); }
            if k == 2 { units = 4; }
            if k == 3 { units = -4; }
        }
        assert(s.dispatch_accessible(state, actions, requests, edits) == 7);
        let value, changed = s.apply_accessible_number(1, 0, edits);
        assert(value * 4 == units && changed == (units != 0));
        let second, again = s.apply_accessible_number(1, 0, edits);
        assert(!again && second == 0 && state.focus == 77 && actions.len == 0);
    }
    edits.clear();
    assert(s.dispatch_accessible(state, actions, [inc], edits) == 1);
    let stale, applied = s.apply_accessible_number(1, 0.5, edits);
    let old, revived = s.apply_accessible_number(1, 0, edits);
    assert(!applied && stale == 0.5 && !revived && old == 0);
    let other = kgpui::SemanticNode { id: 2, parent: 0, role: kgpui::Role.SpinButton, bounds: bounds, enabled: true, aria: kgpui::Aria { has_number: true, number: 5, .. }, .. };
    assert(s.add_semantic(other, "Count") == 1);
    let spin = kgpui::AccessibleRequest { target: kgpui::SemanticTarget { s.generation, 2 }, kind: down, .. };
    let invalid = kgpui::AccessibleRequest { target: target, kind: set, number: binary::f64_of_bits(0x7ff8000000000000), .. };
    assert(s.dispatch_accessible(state, actions, [inc, spin, invalid, inc], edits) == 3);
    var editor = kgpui::Editor { .. };
    assert(!s.apply_accessible_edits(1, editor, edits, ""));
    let count, acted = s.apply_accessible_number(2, 5, edits);
    let number, updated = s.apply_accessible_number(1, 0, edits);
    assert(acted && count == 4 && updated && number == 0.5);
    assert(s.dispatch_accessible(state, actions, [reset], edits) == 1);
    s.begin_semantics();
    assert(s.add_semantic(node, "New") == 0 && s.dispatch_accessible(state, actions, [inc, dec], edits) == 0);
    let fresh, old_request = s.apply_accessible_number(1, 0, edits);
    assert(!old_request && fresh == 0);
    let max_finite = binary::f64_of_bits(0x7fefffffffffffff);
    let large = kgpui::Aria { has_number: true, has_step: true, number: max_finite, step: max_finite, .. };
    assert(large.step_number(max_finite, true) == max_finite);
    var split = node;
    split.role = kgpui::Role.Splitter;
    assert(split.accepts_accessible(set) && split.accepts_accessible(up));
    split.aria.has_number = false;
    assert(!split.accepts_accessible(down));
    for role in [kgpui::Role.ProgressIndicator, kgpui::Role.Meter, kgpui::Role.Button, kgpui::Role.TextField] {
        var n = node;
        n.role = role;
        assert(!n.accepts_accessible(up) && !n.accepts_accessible(set));
    }
    var blocked = node;
    blocked.busy = true;
    assert(!blocked.accepts_accessible(down));
    blocked.busy = false;
    blocked.enabled = false;
    assert(!blocked.accepts_accessible(up));
    blocked.enabled = true;
    blocked.aria.minimum = 0;
    blocked.aria.maximum = 0;
    assert(!blocked.accepts_accessible(set));
    print("16384 ordered numeric action sequences, stale values, controls, isolation and clamping passed");
}

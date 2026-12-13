import kgpui from "..";
import std;
fn main() {
    precedence();
    var stack = kgpui::KeyContexts { .. };
    var map = kgpui::Keymap { .. };
    assert(stack.push_context("Workspace os=macos"));
    assert(stack.push_context("Pane project=open"));
    assert(stack.push_context("Editor mode = full mode=other 文本"));
    let key = kgpui::Key { 1, 2 };
    for expr in ["Workspace > Pane > Editor", "Editor && (mode == full || !Workspace)", "Editor && missing != value", "!Terminal && 文本", "Pane > !Workspace", "Workspace > (Editor && !Panel)"] {
        assert(map.bind_keys([key], 42, expr));
        assert(map.key_depth(stack, map.rules.len - 1) == 3);
    }
    for bad in ["Editor &&", "(Editor", "mode == full == other", "A || | B", "!", "a b", "A && (B || C))"] { assert(!map.bind_keys([key], 42, bad)); }
    assert(map.bind_keys([key], 3, "Workspace && !Editor") && map.key_depth(stack, 6) < 0);
    assert(stack.pop_context() && map.key_depth(stack, 6) == 1);
    // Descendant (A > B) backtracks across repeated outer context names.
    var nested = kgpui::KeyContexts { .. };
    assert(nested.push_context("Pane"));
    assert(nested.push_context("Modal"));
    assert(nested.push_context("Pane"));
    assert(nested.push_context("Editor"));
    var back_map = kgpui::Keymap { .. };
    assert(back_map.bind_keys([key], 77, "Pane > !Modal"));
    assert(back_map.key_depth(nested, 0) == 4);
    print("Context predicates passed");
}

fn precedence() {
    var map = kgpui::Keymap { .. };
    var contexts = kgpui::KeyContexts { .. };
    assert(contexts.push_context("Workspace"));
    assert(contexts.push_context("Editor mode=full"));
    let a = kgpui::Key { 1, 0 };
    let b = kgpui::Key { 2, 1 };
    let c = kgpui::Key { 3, 0 };
    var matches = kgpui::KeyMatches { .. };
    assert(map.bind_keys([a], 1, "Editor"));
    assert(map.bind_keys([a], 2, "Workspace"));
    assert(map.bind_keys([a], 3, "Editor", kgpui::BindingMode.Run, 2));
    map.matches_for(contexts, [a], matches);
    assert(matches.exact.len == 3 && matches.exact[0].index == 2 && matches.exact[1].index == 0);
    assert(map.bind_keys([a], 0, "Editor", kgpui::BindingMode.Disable, 1));
    map.matches_for(contexts, [a], matches);
    assert(matches.exact.len == 2 && matches.exact[0].index == 0);
    assert(map.bind_keys([a], 1, "Editor", kgpui::BindingMode.Unbind));
    assert(map.bind_keys([a, b], 4, "Workspace"));
    assert(map.bind_keys([a, c], 5, "Editor"));
    map.matches_for(contexts, [a], matches);
    assert(matches.pending && matches.exact.len == 1 && matches.exact[0].index == 1);
    var offers: kgpui::KeyCandidate[>..<] = [];
    map.possible_next(contexts, [a], offers);
    assert(offers.len == 2 && offers[0].index == 6 && offers[1].index == 5);
    assert(map.bind_keys([a, c], 0, "Editor", kgpui::BindingMode.Disable));
    map.possible_next(contexts, [a], offers);
    assert(offers.len == 1 && offers[0].index == 5);
    assert(map.bind_keys([a], 8, "Editor"));
    map.matches_for(contexts, [a], matches);
    assert(!matches.pending && matches.exact[0].index == 8);
    map.clear_keymap();
    map.matches_for(contexts, [a], matches);
    assert(!matches.pending && matches.exact.len == 0);
    // Shallow global chord must not hijack a deeper local exact binding.
    assert(map.bind_keys([a], 10, "Editor"));
    assert(map.bind_keys([a, b], 11, "Workspace"));
    map.matches_for(contexts, [a], matches);
    assert(!matches.pending && matches.exact.len == 1 && matches.exact[0].index == 0);
    // Unbinding action 12 on [a, c] must not suppress live action 13 on [a, c].
    assert(map.bind_keys([a, c], 13, "Editor"));
    assert(map.bind_keys([a, c], 12, "Editor", kgpui::BindingMode.Unbind));
    map.matches_for(contexts, [a], matches);
    assert(matches.pending);
    var all_offers: kgpui::KeyCandidate[>..<] = [];
    map.possible_next(contexts, [], all_offers);
    assert(all_offers.len >= 2);
}

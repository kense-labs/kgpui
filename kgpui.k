namespace kgpui;
import view;
import events;
import motion;
import interaction;
import touch;
import transfer;
import inspect;
import editor;
import text;
import grapheme;
import linebreak;
import app;
import executor;
import focus;
import list;
import recycle;
import runtime;
import scene;
import semantics;
import assets;
import path;
import svg;
import document;
import gradient;
import svg_draw;
import inflate;
import png;
import layout;
import std;
// Positive, unique element IDs belong to the caller.
// Keep State across frames. Dispatch once per ordered input event.
struct Rect { x: f32, y: f32, w: f32, h: f32 }
struct Target { id: i64, bounds: Rect, focusable: bool, enabled: bool }
struct State { focus: i64, capture: i64, hover: i64, keyboard: bool }
struct Input {
    x:        f32, y: f32, down: bool, up: bool, tab: bool, reverse: bool,
    activate: bool, cancel: bool,
}

fn inside(r: Rect, x: f32, y: f32) -> bool {
    x >= r.x && x < r.x + r.w && y >= r.y && y < r.y + r.h
}

// Return one activation ID or zero. An inert top layer still blocks clicks.
fn dispatch(state: State&, targets: const Target[:], event: Input) -> i64 {
    if event.cancel { state = State { .. }; return 0; }
    var hit = 0;
    var hitFocus = 0;
    var current = -1;
    var captured = false;
    for i in targets.len {
        let t = targets[i];
        if t.focusable && t.id == state.focus { current = i; }
        if t.enabled && t.id == state.capture { captured = true; }
        if inside(t.bounds, event.x, event.y) {
            hit = if t.enabled { t.id } else { 0 };
            hitFocus = if t.focusable { t.id } else { 0 };
        }
    }
    state.hover = hit;
    if !captured { state.capture = 0; }
    if current < 0 { state.focus = 0; }
    if event.down {
        state.keyboard = false;
        state.capture = hit;
        state.focus = hitFocus;
    }
    if event.up {
        let pressed = state.capture;
        state.capture = 0;
        if pressed != 0 && pressed == hit { return hit; }
    }
    if event.tab && !event.down {
        state.keyboard = true;
        if current < 0 && event.reverse { current = 0; }
        for step in targets.len {
            current = (current + (if event.reverse { targets.len - 1 } else { 1 })) % targets.len;
            if targets[current].focusable {
                state.focus = targets[current].id;
                break;
            }
        }
    }
    if event.activate {
        state.keyboard = true;
        for t in targets {
            if t.id == state.focus && t.enabled { return t.id; }
        }
    }
    0
}

// RGB values are independent of the native canvas format.
struct Color { r: u8, g: u8, b: u8 }
fn gray(v: u8) -> Color { Color { v, v, v } }
struct Face {
    fill:    Color, ink: Color, border: Color, radius: f32,
    outline: bool, transparent: bool,
}

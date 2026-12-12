namespace kgpui;
import math;

struct Spring { stiffness: f64, damping: f64, mass: f64 }
struct Motion { position: f64, velocity: f64 }

// Exact solution for a fixed target during this interval. Carry both state
// components across retargets. Reject nonphysical parameters without mutation.
fn advance(config: Spring, state: Motion&, target: f64, dt: f64, reduced: bool = false) -> bool {
    if config.mass <= 0 || config.stiffness <= 0 || config.damping < 0 || dt < 0 { return false; }
    for x in [config.mass, config.stiffness, config.damping, target, dt, state.position, state.velocity] {
        if !is_finite(x) { return false; }
    }
    if reduced { state = Motion { target, 0 }; return true; }
    if dt == 0 { return true; }
    let omega2 = config.stiffness / config.mass;
    let decay = config.damping / (2 * config.mass);
    let diff = decay * decay - omega2;
    let x = state.position - target;
    let v = state.velocity;
    var c = 0.0;
    var s = 0.0;
    if diff == 0 {
        c = exp(-decay * dt);
        s = dt * c;
    } else if diff < 0 {
        let w = sqrt(-diff);
        let envelope = exp(-decay * dt);
        c = envelope * cos(w * dt);
        s = envelope * sin(w * dt) / w;
    } else {
        let w = sqrt(diff);
        let slow = exp(-omega2 / (decay + w) * dt);
        let fast = exp(-(decay + w) * dt);
        c = (slow + fast) / 2;
        s = slow * (-expm1(-2 * w * dt)) / (2 * w);
    }
    let position = target + c * x + s * (decay * x + v);
    let velocity = c * v - s * (omega2 * x + decay * v);
    if !is_finite(position) || !is_finite(velocity) { return false; }
    state = Motion { position, velocity };
    true
}

// KUI's Slide parameters are specified as angular frequency, not stiffness.
struct Slide { from: f32, velocity: f32, at: i64 = -2000 }
struct Sample { value: f32, speed: f32, active: bool }
fn sample(s: Slide, target: f32, omega: f32, now: i64, reduced: bool = false) -> Sample {
    let t: f32 = max(0, now - s.at) / 1000.0;
    if reduced || t > 1.6 { return Sample { target, 0, false }; }
    let d = s.from - target;
    let k = s.velocity + omega * d;
    let e = exp(-omega * t);
    let offset = (d + k * t) * e;
    let speed = (s.velocity - omega * k * t) * e;
    if abs(offset) < 0.0008 && abs(speed) < 0.012 { return Sample { target, 0, false }; }
    Sample { target + offset, speed, true }
}
fn cubic_out(x: f32, x1: f32, x2: f32) -> f32 {
    if x <= 0 || x >= 1 { return clamp(x, 0.0, 1.0); }
    var lo: f32 = 0;
    var hi: f32 = 1;
    for i in 14 {
        let t: f32 = (lo + hi) * 0.5;
        let v = 1 - t;
        let at = 3 * x1 * v * v * t + 3 * x2 * v * t * t + t * t * t;
        if at < x { lo = t; } else { hi = t; }
    }
    let u: f32 = 1 - (lo + hi) * 0.5;
    1 - u * u * u
}

struct Transition { slide: Slide = Slide { .. }, target: bool }
fn transition_sample(s: Transition, omega: f32, now: i64, reduced: bool) -> Sample {
    s.slide.sample(if s.target { 1.0 } else { 0.0 }, omega, now, reduced)
}
fn retarget(s: Transition&, target: bool, omega: f32, now: i64, reduced: bool) {
    if reduced {
        s.target = target;
        s.slide = Slide { if target { 1.0 } else { 0.0 }, 0, now - 2000 };
        return;
    }
    if s.target == target { return; }
    let v = s.transition_sample(omega, now, false);
    s.slide = Slide { v.value, v.speed, now };
    s.target = target;
}

// Retarget a scalar without discontinuities. A drag or reduced motion
// commits the endpoint, so enabling motion again cannot replay an old slide.
struct AnimatedValue { slide: Slide = Slide { .. }, target: f32, ready: bool }
fn follow(v: AnimatedValue&, target: f32, seconds: f32, now: i64, immediate: bool = false) -> Sample {
    if !v.ready || immediate || seconds <= 0 {
        v = AnimatedValue { Slide { target, 0, now - 2000 }, target, true };
        return Sample { target, 0, false };
    }
    let omega: f32 = 5.236 / seconds;
    let current = v.slide.sample(v.target, omega, now);
    if target != v.target {
        v.slide = Slide { current.value, current.speed, now };
        v.target = target;
        return Sample { current.value, current.speed, true };
    }
    current
}

struct Tween { start: f32, end: f32, at: f64, duration: f64 }
fn sample(t: Tween, now: f64, reduced: bool) -> f32 {
    if reduced || t.duration <= 0 || now >= t.at + t.duration { return t.end; }
    if now <= t.at { return t.start; }
    let x = ((now - t.at) / t.duration) as f32;
    t.start + (t.end - t.start) * x * x * (3 - 2 * x)
}

// Mobile infrastructure model shared by Android, iOS and deterministic hosts.
// The platform adapters fill these values from native callbacks. Rendering and
// policy code can consume the same bounded records in headless tests.
namespace kgpui;
import std;

const MOBILE_MIN_DIMENSION:       i32 = 160;
const MOBILE_MAX_DIMENSION:       i32 = 4096;
const MOBILE_MAX_INSET:           i32 = 1024;
const MOBILE_MAX_POINTER_ID:      i32 = 65535;
const MOBILE_MAX_FRAME_BUDGET_MS: i32 = 1000;

enum MobileOrientation { Portrait, Landscape }
enum MobileInputPhase { Down, Move, Up, Cancel }
enum MobileLifecycleEvent { Launch, Foreground, Background, Pause, Resume, Terminate }

struct MobileInsets {
    top:    i32,
    right:  i32,
    bottom: i32,
    left:   i32,
}

struct MobileViewport {
    width_pt:           i32,
    height_pt:          i32,
    scale_milli:        i32,
    orientation:        MobileOrientation,
    insets:             MobileInsets,
    keyboard_height_pt: i32,
}

struct MobileInputEvent {
    phase:          MobileInputPhase,
    pointer_id:     i32,
    x_pt:           i32,
    y_pt:           i32,
    pressure_milli: i32,
    timestamp_ms:   i64,
    text:           u8[>..<],
}

struct MobileHostCapabilities {
    protocol_version:  i32,
    operation_mask:    i64,
    max_frame_bytes:   i32,
    max_touch_points:  i32,
    has_ime:           bool,
    has_accessibility: bool,
    has_media:         bool,
    has_notifications: bool,
    renderer:          u8[>..<],
}

struct MobileFrameRequest {
    frame_seq:        i64,
    timestamp_ms:     i64,
    needs_redraw:     bool,
    active_animation: bool,
    foreground:       bool,
}

struct MobileFrameMetrics {
    frame_seq:  i64,
    layout_ns:  i64,
    input_ns:   i64,
    paint_ns:   i64,
    submit_ns:  i64,
    present_ns: i64,
    nodes:      i64,
    commands:   i64,
    bytes:      i64,
    repainted:  bool,
    frame_hash: i64,
}

// A host adapter owns the native surface and reports only this bounded
// contract to the portable KGPUI application layer.
fn valid_mobile_host_capabilities_contract(protocol_version: i32, max_frame_bytes: i32, max_touch_points: i32) -> bool
    requires protocol_bounded: protocol_version >= 0 && protocol_version <= 255
    requires frame_bytes_bounded: max_frame_bytes >= 0 && max_frame_bytes <= 67108864
    requires touch_points_bounded: max_touch_points >= 0 && max_touch_points <= 64
    ensures exact: result == (protocol_version >= 1 && max_frame_bytes >= 1 && max_touch_points >= 1)
{
    return protocol_version >= 1 && max_frame_bytes >= 1 && max_touch_points >= 1;
}

fn valid_mobile_host_capabilities(caps: const MobileHostCapabilities&) -> bool {
    if caps.operation_mask < 0 { return false; }
    return valid_mobile_host_capabilities_contract(caps.protocol_version, caps.max_frame_bytes, caps.max_touch_points);
}

fn mobile_lifecycle_transition_allowed(from: MobileLifecycleEvent, to: MobileLifecycleEvent) -> bool
    ensures launch_rule: !(from == MobileLifecycleEvent.Launch) || result == (to == MobileLifecycleEvent.Foreground || to == MobileLifecycleEvent.Terminate)
    ensures foreground_rule: !(from == MobileLifecycleEvent.Foreground) || result == (to == MobileLifecycleEvent.Background || to == MobileLifecycleEvent.Pause || to == MobileLifecycleEvent.Terminate)
    ensures background_rule: !(from == MobileLifecycleEvent.Background) || result == (to == MobileLifecycleEvent.Foreground || to == MobileLifecycleEvent.Terminate)
    ensures pause_rule: !(from == MobileLifecycleEvent.Pause) || result == (to == MobileLifecycleEvent.Resume || to == MobileLifecycleEvent.Terminate)
    ensures resume_rule: !(from == MobileLifecycleEvent.Resume) || result == (to == MobileLifecycleEvent.Foreground || to == MobileLifecycleEvent.Background || to == MobileLifecycleEvent.Pause || to == MobileLifecycleEvent.Terminate)
    ensures terminate_rule: !(from == MobileLifecycleEvent.Terminate) || !result
{
    if from == MobileLifecycleEvent.Launch {
        return to == MobileLifecycleEvent.Foreground || to == MobileLifecycleEvent.Terminate;
    }
    if from == MobileLifecycleEvent.Foreground {
        return to == MobileLifecycleEvent.Background || to == MobileLifecycleEvent.Pause || to == MobileLifecycleEvent.Terminate;
    }
    if from == MobileLifecycleEvent.Background {
        return to == MobileLifecycleEvent.Foreground || to == MobileLifecycleEvent.Terminate;
    }
    if from == MobileLifecycleEvent.Pause {
        return to == MobileLifecycleEvent.Resume || to == MobileLifecycleEvent.Terminate;
    }
    if from == MobileLifecycleEvent.Resume {
        return to == MobileLifecycleEvent.Foreground || to == MobileLifecycleEvent.Background ||
               to == MobileLifecycleEvent.Pause || to == MobileLifecycleEvent.Terminate;
    }
    return false;
}

fn can_accept_mobile_frame_contract(protocol_version: i32, required_protocol: i32,
                                    foreground: bool, needs_redraw: bool, active_animation: bool,
                                    frame_bytes: i64, max_frame_bytes: i64) -> bool
    requires valid_protocol: required_protocol >= 1 && required_protocol <= 255
    requires valid_caps_protocol: protocol_version >= 1 && protocol_version <= 255
    requires valid_max_frame_bytes: max_frame_bytes >= 1 && max_frame_bytes <= 67108864
    requires valid_frame_bytes: frame_bytes >= 0 && frame_bytes <= 67108864
    ensures exact: result == (protocol_version == required_protocol && foreground &&
        (needs_redraw || active_animation) && frame_bytes <= max_frame_bytes)
{
    return protocol_version == required_protocol && foreground &&
        (needs_redraw || active_animation) && frame_bytes <= max_frame_bytes;
}

fn can_accept_mobile_frame(caps: const MobileHostCapabilities&, request: const MobileFrameRequest&,
                           required_protocol: i32, frame_bytes: i64) -> bool {
    if caps.operation_mask < 0 || caps.protocol_version < 1 || caps.protocol_version > 255 ||
       caps.max_frame_bytes < 1 || caps.max_frame_bytes > 67108864 ||
       caps.max_touch_points < 1 || caps.max_touch_points > 64 ||
       required_protocol < 1 || required_protocol > 255 || frame_bytes < 0 || frame_bytes > 67108864 { return false; }
    return can_accept_mobile_frame_contract(
        caps.protocol_version, required_protocol, request.foreground,
        request.needs_redraw, request.active_animation, frame_bytes, caps.max_frame_bytes,
    );
}

fn clamp_mobile_dimension(value: i32) -> i32
    ensures lower: result >= MOBILE_MIN_DIMENSION
    ensures upper: result <= MOBILE_MAX_DIMENSION
    ensures preserves: !(value >= MOBILE_MIN_DIMENSION && value <= MOBILE_MAX_DIMENSION) || result == value
{
    if value < MOBILE_MIN_DIMENSION { return MOBILE_MIN_DIMENSION; }
    if value > MOBILE_MAX_DIMENSION { return MOBILE_MAX_DIMENSION; }
    return value;
}

fn clamp_mobile_scale_milli(value: i32) -> i32
    ensures lower: result >= 250
    ensures upper: result <= 8000
    ensures preserves: !(value >= 250 && value <= 8000) || result == value
{
    if value < 250 { return 250; }
    if value > 8000 { return 8000; }
    return value;
}

fn clamp_mobile_inset(value: i32) -> i32
    ensures lower: result >= 0
    ensures upper: result <= MOBILE_MAX_INSET
    ensures preserves: !(value >= 0 && value <= MOBILE_MAX_INSET) || result == value
{
    if value < 0 { return 0; }
    if value > MOBILE_MAX_INSET { return MOBILE_MAX_INSET; }
    return value;
}

fn clamp_mobile_pointer_id(value: i32) -> i32
    ensures lower: result >= 0
    ensures upper: result <= MOBILE_MAX_POINTER_ID
    ensures preserves: !(value >= 0 && value <= MOBILE_MAX_POINTER_ID) || result == value
{
    if value < 0 { return 0; }
    if value > MOBILE_MAX_POINTER_ID { return MOBILE_MAX_POINTER_ID; }
    return value;
}

fn effective_width(viewport: MobileViewport) -> i32
    requires valid_width: viewport.width_pt >= MOBILE_MIN_DIMENSION && viewport.width_pt <= MOBILE_MAX_DIMENSION
    requires valid_height: viewport.height_pt >= MOBILE_MIN_DIMENSION && viewport.height_pt <= MOBILE_MAX_DIMENSION
{
    if viewport.orientation == MobileOrientation.Landscape {
        return clamp_mobile_dimension(viewport.height_pt);
    }
    return clamp_mobile_dimension(viewport.width_pt);
}

fn effective_height(viewport: MobileViewport) -> i32
    requires valid_width: viewport.width_pt >= MOBILE_MIN_DIMENSION && viewport.width_pt <= MOBILE_MAX_DIMENSION
    requires valid_height: viewport.height_pt >= MOBILE_MIN_DIMENSION && viewport.height_pt <= MOBILE_MAX_DIMENSION
{
    if viewport.orientation == MobileOrientation.Landscape {
        return clamp_mobile_dimension(viewport.width_pt);
    }
    return clamp_mobile_dimension(viewport.height_pt);
}

fn content_width(viewport: MobileViewport) -> i32
    requires valid_width: viewport.width_pt >= MOBILE_MIN_DIMENSION && viewport.width_pt <= MOBILE_MAX_DIMENSION
    requires valid_height: viewport.height_pt >= MOBILE_MIN_DIMENSION && viewport.height_pt <= MOBILE_MAX_DIMENSION
    requires valid_left: viewport.insets.left >= 0 && viewport.insets.left <= MOBILE_MAX_INSET
    requires valid_right: viewport.insets.right >= 0 && viewport.insets.right <= MOBILE_MAX_INSET
{
    let width = effective_width(viewport);
    let used = clamp_mobile_inset(viewport.insets.left) + clamp_mobile_inset(viewport.insets.right);
    if used >= width { return 0; }
    return width - used;
}

fn content_height(viewport: MobileViewport) -> i32
    requires valid_width: viewport.width_pt >= MOBILE_MIN_DIMENSION && viewport.width_pt <= MOBILE_MAX_DIMENSION
    requires valid_height: viewport.height_pt >= MOBILE_MIN_DIMENSION && viewport.height_pt <= MOBILE_MAX_DIMENSION
    requires valid_top: viewport.insets.top >= 0 && viewport.insets.top <= MOBILE_MAX_INSET
    requires valid_bottom: viewport.insets.bottom >= 0 && viewport.insets.bottom <= MOBILE_MAX_INSET
    requires valid_keyboard: viewport.keyboard_height_pt >= 0 && viewport.keyboard_height_pt <= MOBILE_MAX_INSET
{
    let height = effective_height(viewport);
    let keyboard = clamp_mobile_inset(viewport.keyboard_height_pt);
    let used = clamp_mobile_inset(viewport.insets.top) + clamp_mobile_inset(viewport.insets.bottom) + keyboard;
    if used >= height { return 0; }
    return height - used;
}

fn should_schedule_frame(request: MobileFrameRequest) -> bool
    ensures background_pauses: request.foreground || !result
    ensures active_work_runs: !(request.foreground && (request.needs_redraw || request.active_animation)) || result
{
    if !request.foreground { return false; }
    return request.needs_redraw || request.active_animation;
}

fn frame_budget_exceeded(metrics: MobileFrameMetrics, budget_ms: i32) -> bool
    requires valid_budget: budget_ms >= 1 && budget_ms <= MOBILE_MAX_FRAME_BUDGET_MS
    requires valid_layout: metrics.layout_ns >= 0 && metrics.layout_ns <= 1000000000000
    requires valid_input: metrics.input_ns >= 0 && metrics.input_ns <= 1000000000000
    requires valid_paint: metrics.paint_ns >= 0 && metrics.paint_ns <= 1000000000000
    requires valid_submit: metrics.submit_ns >= 0 && metrics.submit_ns <= 1000000000000
    requires valid_present: metrics.present_ns >= 0 && metrics.present_ns <= 1000000000000
{
    let total = metrics.layout_ns + metrics.input_ns + metrics.paint_ns + metrics.submit_ns + metrics.present_ns;
    return total > budget_ms * 1000000;
}

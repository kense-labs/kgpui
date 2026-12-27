import kgpui from "..";

fn main() {
    let caps = kgpui::MobileHostCapabilities {
        protocol_version:  3,
        operation_mask:    255,
        max_frame_bytes:   1048576,
        max_touch_points:  10,
        has_ime:           true,
        has_accessibility: true,
        has_media:         true,
        has_notifications: true,
        renderer:          "metal",
    };
    assert(kgpui::valid_mobile_host_capabilities(caps));
    let blocked_caps = kgpui::MobileHostCapabilities {
        protocol_version:  0,
        operation_mask:    255,
        max_frame_bytes:   1048576,
        max_touch_points:  10,
        has_ime:           true,
        has_accessibility: true,
        has_media:         true,
        has_notifications: true,
        renderer:          "metal",
    };
    assert(!kgpui::valid_mobile_host_capabilities(blocked_caps));
    assert(kgpui::mobile_lifecycle_transition_allowed(kgpui::MobileLifecycleEvent.Launch, kgpui::MobileLifecycleEvent.Foreground));
    assert(kgpui::mobile_lifecycle_transition_allowed(kgpui::MobileLifecycleEvent.Foreground, kgpui::MobileLifecycleEvent.Pause));
    assert(kgpui::mobile_lifecycle_transition_allowed(kgpui::MobileLifecycleEvent.Pause, kgpui::MobileLifecycleEvent.Resume));
    assert(!kgpui::mobile_lifecycle_transition_allowed(kgpui::MobileLifecycleEvent.Terminate, kgpui::MobileLifecycleEvent.Foreground));
    assert(kgpui::can_accept_mobile_frame(caps, kgpui::MobileFrameRequest { needs_redraw: true, foreground: true, .. }, 3, 1024));
    assert(!kgpui::can_accept_mobile_frame(caps, kgpui::MobileFrameRequest { needs_redraw: true, foreground: false, .. }, 3, 1024));
    assert(!kgpui::can_accept_mobile_frame(caps, kgpui::MobileFrameRequest { needs_redraw: true, foreground: true, .. }, 2, 1024));
    assert(!kgpui::can_accept_mobile_frame(caps, kgpui::MobileFrameRequest { active_animation: true, foreground: true, .. }, 3, 2000000));

    assert(kgpui::clamp_mobile_dimension(1) == 160);
    assert(kgpui::clamp_mobile_dimension(393) == 393);
    assert(kgpui::clamp_mobile_dimension(9000) == 4096);
    assert(kgpui::clamp_mobile_scale_milli(100) == 250);
    assert(kgpui::clamp_mobile_scale_milli(300) == 300);
    assert(kgpui::clamp_mobile_scale_milli(9000) == 8000);
    assert(kgpui::clamp_mobile_inset(-1) == 0);
    assert(kgpui::clamp_mobile_inset(34) == 34);
    assert(kgpui::clamp_mobile_inset(5000) == 1024);

    let portrait = kgpui::MobileViewport {
        width_pt:           393,
        height_pt:          852,
        scale_milli:        3000,
        orientation:        kgpui::MobileOrientation.Portrait,
        insets:             kgpui::MobileInsets { top: 59, right: 0, bottom: 34, left: 0 },
        keyboard_height_pt: 0,
    };
    assert(kgpui::effective_width(portrait) == 393);
    assert(kgpui::effective_height(portrait) == 852);
    assert(kgpui::content_width(portrait) == 393);
    assert(kgpui::content_height(portrait) == 759);

    var landscape = portrait;
    landscape.orientation = kgpui::MobileOrientation.Landscape;
    landscape.insets = kgpui::MobileInsets { top: 0, right: 44, bottom: 0, left: 44 };
    assert(kgpui::effective_width(landscape) == 852);
    assert(kgpui::effective_height(landscape) == 393);
    assert(kgpui::content_width(landscape) == 764);

    assert(!kgpui::should_schedule_frame(kgpui::MobileFrameRequest { needs_redraw: true, foreground: false, .. }));
    assert(kgpui::should_schedule_frame(kgpui::MobileFrameRequest { needs_redraw: true, foreground: true, .. }));
    assert(kgpui::should_schedule_frame(kgpui::MobileFrameRequest { active_animation: true, foreground: true, .. }));
    assert(!kgpui::should_schedule_frame(kgpui::MobileFrameRequest { foreground: true, .. }));

    let metrics = kgpui::MobileFrameMetrics { layout_ns: 2_000_000, input_ns: 1_000_000, paint_ns: 8_000_000, submit_ns: 3_000_000, present_ns: 2_000_000, .. };
    assert(!kgpui::frame_budget_exceeded(metrics, 16));
    assert(kgpui::frame_budget_exceeded(metrics, 10));
    print("Mobile viewport, lifecycle scheduling and frame budget policies passed");
}

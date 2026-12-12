import kgpui from "..";
import kgpui.background;
import std;
fn main() {
    var app = kgpui::App<bool> { .. };
    let owner = app.open_window(1);
    var cache = kgpui::ImageCache { .. };
    var loader = background::ImageLoader { .. };
    let file = kgpui::ImageOptions { source: kgpui::ImageSource.File, .. };
    assert(app.take_frame(owner) && loader.start_images(2, 3));
    let a = app.use_image(cache, owner, "tests/tiles.gif", file).ticket;
    let b = cache.fetch_image("absent.png", file).ticket;
    let c = cache.fetch_image("old").ticket;
    assert(loader.submit_image(cache, a, []) && !loader.submit_image(cache, a, []));
    assert(loader.submit_image(cache, b, []) && loader.submit_image(cache, c, embed_file("frames.png")));
    assert(app.remove_image(cache, c));
    let d = cache.fetch_image("old").ticket;
    assert(!loader.submit_image(cache, d, embed_file("frames.png")));
    while loader.pending.len > 0 { assert(loader.drain_images(app, cache, 1) <= 1); }
    assert(app.take_frame(owner) && cache.image_state(a) == kgpui::ImageState.Ready);
    assert(cache.image_state(d) == kgpui::ImageState.Pending && cache.image_error(b) == kgpui::ImageError.NotFound);
    assert(loader.submit_image(cache, d, embed_file("frames.png")));
    while loader.pending.len > 0 { let n = loader.drain_images(app, cache, 2); }
    assert(cache.image_state(d) == kgpui::ImageState.Ready);
    let e = cache.fetch_image("cancel").ticket;
    assert(loader.submit_image(cache, e, embed_file("frames.png")));
    loader.stop_images(app, cache);
    assert(cache.image_error(e) == kgpui::ImageError.Cancelled && loader.start_images());
    loader.stop_images(app, cache);
    app.shutdown();
    print("Image workers, file and embedded loads, queue bounds, stale replies and cancellation passed");
}

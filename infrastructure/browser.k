namespace browser;
import base64;
import binary;
import std;

// Each record occupies one line. Encode arbitrary UTF-8 fields separately.
fn encode(text: const u8[:]) -> u8[>..] {
    var data: u8[>..] = [];
    base64::encode(data, text);
    data
}

fn present(scene: kgpui::Scene&) {
    for button in scene.buttons {
        print("button ", button.id, " ", if button.focusable { 1 } else { 0 }, " ", if button.enabled { 1 } else { 0 }, " ",
            if button.busy { 1 } else { 0 }, " ", button.checked, " ", encode(scene.bytes[button.start..button.start + button.length]));
    }
    for cmd in scene.commands {
        let c = cmd.clip;
        let r = cmd.rect;
        let ink = cmd.ink;
        let alpha: u8[>..] = if cmd.opacity == 1 { "" } else { str("opacity ", cmd.opacity, " ") };
        let prefix = str(alpha, c.x, " ", c.y, " ", c.w, " ", c.h, " ", r.x, " ", r.y, " ", r.w, " ", r.h, " ", ink.r, " ", ink.g, " ", ink.b, " ");
        match cmd.paint {
            Fill f => print(prefix, "fill ", f.radius),
            Stroke s => print(prefix, "stroke ", s.radius, " ", s.width),
            Ellipse => print(prefix, "ellipse"),
            Line l => print(prefix, "line ", l.width),
            Gradient g => print(prefix, "gradient ", g.end.r, " ", g.end.g, " ", g.end.b, " ", if g.vertical { 1 } else { 0 }),
            Path p => {
                var line = str(prefix, "path ", p.width, " ", p.period);
                for q in scene.points[p.start..p.start + p.length] {
                    line.append(str(" ", q.x, " ", q.y));
                }
                print(line);
            },
            Asset a => print(prefix, "asset ", a.key, " ", a.version),
            Image im => {
                let pixels = scene.bytes[im.start..im.start + im.width * im.height * 4];
                print(prefix, "image ", im.key, " ", im.version, " ", im.width, " ", im.height, " ", encode(pixels));
            },
            Text t => {
                let text = scene.bytes[t.start..t.start + t.length];
                if t.weight > 0 {
                    print(prefix, "text ", encode(text), " ", t.size, " ", if t.left { 1 } else if t.right { 2 } else { 0 }, " ", if t.ellipsis { 1 } else { 0 }, " ", if t.rtl { 1 } else { 0 }, " ", t.weight);
                } else { print(prefix, "text ", encode(text), " ", t.size, " ", if t.left { 1 } else if t.right { 2 } else { 0 }, if t.rtl { if t.ellipsis { " 1 1" } else { " 0 1" } } else if t.ellipsis { " 1" } else { "" }); }
            },
        }
    }
}

// Compact little-endian binary scene frame ("KGPB" v1) avoiding per-command
// ASCII float formatting and per-image/text Base64 overhead.
fn encode_scene_binary(scene: kgpui::Scene&, out: u8[>..]&) -> bool {
    out.clear();
    if scene.commands.len > 1048576 { return false; }
    out.append("KGPB");
    binary::write_u32le(out, 1);
    binary::write_u32le(out, scene.commands.len as u32);
    for cmd in scene.commands {
        let c = cmd.clip;
        let r = cmd.rect;
        binary::write_f32le(out, c.x);
        binary::write_f32le(out, c.y);
        binary::write_f32le(out, c.w);
        binary::write_f32le(out, c.h);
        binary::write_f32le(out, r.x);
        binary::write_f32le(out, r.y);
        binary::write_f32le(out, r.w);
        binary::write_f32le(out, r.h);
        binary::write_f32le(out, cmd.opacity);
        out.push(cmd.ink.r);
        out.push(cmd.ink.g);
        out.push(cmd.ink.b);
        match cmd.paint {
            Fill f => {
                out.push(0);
                binary::write_f32le(out, f.radius);
            },
            Stroke s => {
                out.push(1);
                binary::write_f32le(out, s.radius);
                binary::write_f32le(out, s.width);
            },
            Ellipse => {
                out.push(2);
            },
            Line l => {
                out.push(3);
                binary::write_f32le(out, l.width);
            },
            Gradient g => {
                out.push(4);
                out.push(g.end.r);
                out.push(g.end.g);
                out.push(g.end.b);
                out.push(if g.vertical { 1 } else { 0 });
            },
            Path p => {
                if p.start < 0 || p.length < 2 || p.length > 1048576 || p.start + p.length > scene.points.len { out.clear(); return false; }
                out.push(5);
                binary::write_f32le(out, p.width);
                binary::write_f32le(out, p.period);
                binary::write_u32le(out, p.length as u32);
                for q in scene.points[p.start..p.start + p.length] {
                    binary::write_f32le(out, q.x);
                    binary::write_f32le(out, q.y);
                }
            },
            Asset a => {
                out.push(6);
                binary::write_i64le(out, a.key);
                binary::write_i64le(out, a.version);
            },
            Image im => {
                if im.width <= 0 || im.height <= 0 || im.width > 16384 || im.height > 16384 { out.clear(); return false; }
                let byte_len = im.width * im.height * 4;
                if im.start < 0 || im.start + byte_len > scene.bytes.len { out.clear(); return false; }
                out.push(7);
                binary::write_i64le(out, im.key);
                binary::write_i64le(out, im.version);
                binary::write_u32le(out, im.width as u32);
                binary::write_u32le(out, im.height as u32);
                out.append(scene.bytes[im.start..im.start + byte_len]);
            },
            Text t => {
                if t.start < 0 || t.length < 0 || t.start + t.length > scene.bytes.len { out.clear(); return false; }
                out.push(8);
                binary::write_f32le(out, t.size);
                var flags: u8 = 0;
                if t.left { flags |= 1; }
                if t.right { flags |= 2; }
                if t.ellipsis { flags |= 4; }
                if t.rtl { flags |= 8; }
                out.push(flags);
                let w = if t.weight > 0 && t.weight <= 1000 { t.weight as u16 } else { 0 };
                binary::write_u16le(out, w);
                binary::write_u32le(out, t.length as u32);
                out.append(scene.bytes[t.start..t.start + t.length]);
            },
        }
    }
    true
}

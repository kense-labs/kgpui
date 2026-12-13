import os;
import std;

fn fnv1a(bytes: const u8[:]) -> u64 {
    var h: u64 = 14695981039346656037;
    for b in bytes {
        h = (h ^ b) * 1099511628211;
    }
    h
}

fn main() {
    let argv = args();
    if argv.len < 2 { abort("missing command"); }
    let cmd = argv[1];
    if cmd == "hash" && argv.len >= 3 {
        let payload = argv[2];
        print("OK ", payload.len, " ", fnv1a(payload));
        return;
    }
    if cmd == "spin" && argv.len >= 4 {
        let rounds, ok = parse_int(argv[2]);
        assert(ok && rounds >= 0);
        var acc: u64 = 2166136261;
        for i in rounds {
            acc = (acc ^ ((i as u64) & 255)) * 16777619;
        }
        print("SPIN ", argv[3], " ", acc);
        return;
    }
    if cmd == "trap" {
        abort("intentional worker trap");
    }
    abort("unknown worker command");
}

namespace macos;

// Apple 64-bit ABI. Only object, selector, pointer and integer arguments.
// Fixed arities matter on arm64. No structures or floating-point registers.
extern ptr fn pool_push(fp: u64) -> u64;
extern ptr fn pool_pop(fp: u64, token: u64);
extern ptr fn lookup(fp: u64, name: u64) -> u64;
extern ptr fn send0(fp: u64, obj: u64, sel: u64) -> u64;
extern ptr fn send1(fp: u64, obj: u64, sel: u64, a: u64) -> u64;
extern ptr fn send2(fp: u64, obj: u64, sel: u64, a: u64, b: u64) -> u64;
extern ptr fn notify0(fp: u64, obj: u64, sel: u64);
extern ptr fn notify1(fp: u64, obj: u64, sel: u64, a: u64);
extern ptr fn flag0(fp: u64, obj: u64, sel: u64) -> u8;
extern ptr fn flag1(fp: u64, obj: u64, sel: u64, a: u64) -> u8;
extern ptr fn flag2(fp: u64, obj: u64, sel: u64, a: u64, b: u64) -> u8;

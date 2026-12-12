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
extern ptr fn allocate_class(fp: u64, parent: u64, name: u64, extra: u64) -> u64;
extern ptr fn class_operation(fp: u64, type_id: u64);
extern ptr fn add_method(fp: u64, type_id: u64, sel: u64, imp: u64, encoding: u64) -> u8;
extern ptr fn flag3(fp: u64, obj: u64, sel: u64, a: u64, b: u64, c: u64) -> u8;

export raw "kgpui_menu_command" fn menu_command(target: u64, command: u64, sender: u64) {
    receive_command(target, command, sender);
}

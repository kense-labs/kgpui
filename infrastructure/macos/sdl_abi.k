namespace sdl;
extern ptr fn main_thread(fp: u64) -> u8;
extern ptr fn windows_list(fp: u64, count: u64) -> u64;
extern ptr fn free_list(fp: u64, list: u64);
extern ptr fn properties(fp: u64, window: u64) -> u32;
extern ptr fn property(fp: u64, id: u32, name: u64, fallback: u64) -> u64;

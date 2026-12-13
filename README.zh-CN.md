# kgpui

[English](README.md) | 简体中文

**kgpui** 是使用 K 语言编写的企业级 GUI 框架，面向 **100% 无缝替换 Rust GPUI** 而设计，零 Rust GPUI 依赖。提供完整的应用运行时、Flexbox / CSS Grid 布局引擎、延迟与锚定浮层、声明式键上下文与动作分发、应用内拖放、富文本与可交互文本、Unicode 17 排版编辑、多窗口编排、辅助功能以及面向 **macOS（Metal + AppKit）**、**Windows（Direct3D 12 + Win32）** 与 **Web（WASI + Chromium）** 的可选原生平台适配层。

核心库包含 **218 个纯 K 模块**，遵循严格 4 层 DDD 架构（`domain` → `application` / `presentation` → 可选 `infrastructure`），由 [verification/layers.k](verification/layers.k) 自动强制校验，并配备 **90 个 TLA+ 形式化模型** 与 **25 项 Z3 SMT 数学证明**。完整对等矩阵与架构说明见 [docs/GPUI_PARITY_GA.md](docs/GPUI_PARITY_GA.md) 与 [ARCHITECTURE.md](ARCHITECTURE.md)。

## 快速开始

安装 K v0.4.1 后在仓库根目录运行：

```sh
k examples/counter.k      # 原生 GPU 计数器示例
k examples/elements.k     # 声明式元素示例
k examples/virtual_list.k # 百万行虚拟列表示例
```

## 核心能力（Rust GPUI 对等）

| 领域 | 核心能力 | 关键模块 |
| --- | --- | --- |
| **应用与响应式状态** | `App<G>`、`Store<T>`、`Entity<T>`、`View<T>`、`ViewEvents`、`GlobalCell<T>`（合批观察）、`WindowAppearance`（Light/Dark/Vibrant）、`use_keyed_state` / `use_state`、`on_next_frame`、`Executor` | `domain/state/*`、`application/{app,view,view_events,globals,frame_callbacks,executor}.k` |
| **声明式元素与布局** | `div` / `flex` / `grid`（`grid_cols`、`col_span`、`row_span`）、物理边距与定位、容器查询、条件子组（`when` / `when_some` / `children`）、父级作用域类型化 `ElementId`、`on_children_prepainted`、`canvas(id, tag)` | `domain/layout/*`、`presentation/{elements,box,composition,identity,keyed,prepaint,styled}.k` |
| **延迟浮层与锚定定位** | `deferred(priority)` / `with_priority`（逃逸祖先 `overflow_hidden` 与滚动裁剪、按 `(priority, seq)` 稳定绘制与命中）、`anchored` / `anchor_corner` / `anchor_position` / `anchor_offset` / `snap_to_window_with_margin` / `anchor_fit`（`SwitchAxis` / `Clamp` / `None`） | `domain/layout/overlay.k`、`presentation/overlay.k` |
| **输入、快捷键与动作分发** | 声明式事件监听（含 `on_mouse_down_out`）、模态焦点作用域、`key_context` 沿焦点链自动派生（不中断多键和弦）、`Keymap` / `KeyRouter`、`capture_action` / `on_action` Capture → Bubble 派发、`FocusHandle`（`focus` / `blur` / `tab_index` / `tab_group`） | `domain/interaction/{keymap,routed,action_dispatch}.k`、`application/{key_router,routed_input,element_input,element_actions}.k`、`presentation/{listeners,actions}.k` |
| **应用内拖放与分组样式** | `on_drag` / `on_drop` / `on_drag_move` / `drag_over`、`can_drop` 动态过滤与阈值检测；命名 `group` + `group_hover` / `group_active` / `group_focus` / `group_drag_over`（最近祖先遮蔽）；占位保留的 `invisible` / `visible`；`underline` / `line_through` | `domain/interaction/drag_drop.k`、`presentation/{drag,styled}.k` |
| **虚拟列表与滚动** | 百万行 `VirtualList` / `Heights`、`ScrollHandle`（`scroll_to_item`、`scroll_to_bottom`、锚点恢复） | `domain/layout/{list,virtual_list,scroll}.k`、`presentation/virtual_rows.k` |
| **文本、富文本与图像渲染** | `StyledText` / `InteractiveText`（UTF-8 分段合并与点击命中）、Unicode 17 BiDi / 断行 / 归一化、OpenType / TrueType / CFF2 塑形与字形图集、IME 预编辑、圆角阴影/渐变/SVG/路径、PNG/APNG/JPEG/GIF/TIFF/BMP/WebP/ICO/PNM 编解码、动画与弹簧物理 | `domain/editing/*`、`domain/typography/*`、`domain/graphics/*`、`presentation/{styled_text,label_flow,quad,box_shadow,decoration,image,scene}.k` |
| **无障碍与确定性测试** | ARIA 语义树（含数值调整、ActiveDescendant）、macOS VoiceOver、浏览器 DOM/WASI 语义桥接、`TestDriver` 确定性全栈测试驱动 | `domain/accessibility/semantics.k`、`presentation/accessibility.k`、`application/{accessible_actions,test_harness}.k` |

### 声明式浮层、动作与富文本示例

```k
// 1. 延迟锚定浮层（逃逸裁剪 + 视口边缘自动翻转/贴边 + 外部点击关闭）
let popup = draft.child(trigger,
    kgpui::div(4)
        .deferred(2)
        .anchored()
        .anchor_corner(kgpui::AnchorCorner.TopLeft)
        .anchor_offset(0, 32)
        .snap_to_window_with_margin(8)
        .w(180).h(120)
        .on_mouse_down_out(99));

// 2. 键上下文 + 动作派发 + 拖放 + 命名分组样式
let editor = draft.child(root,
    kgpui::div(11)
        .group("pane")
        .track_focus()
        .on_action(500, 5001)
        .on_drop(1, 120)
        .drag_over(kgpui::rgb(0x2563eb), 1));
assert(draft.key_context(editor, "Workbench > Editor mode=normal"));

// 3. 富文本与可交互链接分段
let lbl = draft.child(root, kgpui::div(13).w(140).h(24), "Read docs!");
assert(draft.styled_text(lbl, [
    kgpui::TextHighlight { 5, 9, kgpui::HighlightStyle { has_color: true, color: kgpui::rgb(0x2563eb).ink, underline: true, tag: 33, .. } },
]));
```

## 原生平台适配层

- **桌面 GPU（`kgpui.desktop`）**：基于 K 工具链 `gfx`/`ui` 包，支持 macOS Metal 与 Windows Direct3D 12 离屏回读与多帧复用。
- **多窗口（`kgpui.windows`）**：每窗口独立进程 + 本地回环二进制帧协议，支持跨窗口剪贴板、菜单、IME、无障碍与文件拖放。
- **macOS 原生（`kgpui.macos`、`kgpui.macos_ime`、`kgpui.macos_windows`）**：纯 K FFI 调用 AppKit，提供原生剪贴板（含 SeaHash 元数据与图像）、主菜单/Dock 菜单、VoiceOver 无障碍、文件拖放、SDL3 预编辑候选区定位与窗口几何/遮挡采样。
- **Windows 原生（`kgpui.win32`）**：纯 K FFI 调用 `user32.dll` / `kernel32.dll`（10 条严格审计跳板），提供 UTF-8 ↔ UTF-16LE 代理对编解码、锁内 `GetClipboardSequenceNumber` 防竞态系统剪贴板、主显示器 DPI/几何、窗口可见性采样与支持 64 位动作 ID 双射映射的原生 `HMENU`（`Win32Menu`）。
- **浏览器与 WebAssembly（`kgpui.browser` + `infrastructure/browser/{host,worker}.js`）**：纯核心直接编译为 `wasm32-wasip1`，提供紧凑 `KGPB` v1 二进制场景帧编码（`encode_scene_binary` / `presentBinary`，免逐命令 ASCII/Base64 分配）、完整浏览器平台协议（[browser_platform.k](infrastructure/browser_platform.k) 覆盖 HiDPI 视口、外观模式、单字段隔离 IME 组合与候选框裁剪、单调序列防竞态剪贴板、OS 文件拖放、多点触控缩放/旋转、CSS 光标同步）、零依赖浏览器宿主 ES 模块（[host.js](infrastructure/browser/host.js)，支持 JSPI `stream` 单实例+`AbortSignal`、`command` 降级与 `runMeasured` 同步测量、Canvas 2D 清屏/BoxShadow/纹理 GC/单调版本异步资源加载、键控增量 ARIA DOM 复用更新）以及离主线程 **Web Worker 线程池**（[worker.js](infrastructure/browser/worker.js)，有界并发、FIFO 调度、在途任务硬终止取消、`init_error` 防死锁、真实 `worker.onerror` 崩溃恢复与 `dispose()` 清理）。

## 企业级 GA 验证与形式化证明

| 验证维度 | 覆盖范围 | 实测状态 |
| --- | --- | --- |
| **架构与格式化（`make check`）** | 218 个库模块严格 DDD 依赖检查 + 无基础设施隔离探针 + `k format --check` | macOS / Linux / Windows 全绿 |
| **单元测试与标准语料（`make test`）** | 96 套单元测试、6 项浏览器快照、1,677 万 RGB8↔HSLA 往返、Unicode 17（19,338 断行 / 861,948 BiDi / 1,094,978 归一化）与全套图像参考语料 | macOS / Linux / Windows 4090 全绿 |
| **GPU 像素回读（`make desktop`）** | 48 项 Metal / Direct3D 12 像素回读、多窗口进程与示例冒烟（含 10 子系统联合 `enterprise_e2e_gpu`） | Apple Silicon Metal + RTX 4090 D3D12 全绿 |
| **OS 原生端到端** | macOS `make macos` + `make macos-desktop`（10 项 AppKit+SDL）；Windows `win32_native` + Console Session 1 多窗口 | macOS + Windows 4090 全绿 |
| **WebAssembly / 浏览器端到端（`make wasm wasm-core`）** | 全部 **113 个 `wasm32-wasip1`** 核心单测、浏览器快照、1,677 万色彩往返、Unicode 17 与 8 大图像参考语料 + 真实 Chromium 全栈测试（`stream@1x` / `command@1x` / HiDPI `stream@2x`、Canvas 像素回读、BoxShadow、IME、剪贴板、OS 文件拖放、CDP 多点触控与 AXTree、Web Worker 线程池并行/取消/崩溃恢复、`browser-accessibility` / `browser-composition`） | CI 与本地全绿（浏览器 JS **100.00%** V8 行覆盖） |
| **全平台覆盖率与形式化证明** | 核心 K **>99.3%**、Windows Win32 **97.62%**、macOS AppKit/Metal **97.36%**、浏览器 JS **100.00%**（`940/940`）；**90 个 TLA+ 模型**（含 `DesktopAssetCache`、`KeymapPrecedence`、`WasmRuntime`、`BrowserAssetCache`、`WasmWorkerPool`、`BrowserImeClipboard`、`BrowserPublication`，TLC 全状态 0 错误）+ **25 项 Z3 SMT 数学证明**（52 条 `check-sat`，含 `QuadBorder.smt2`、`ShadowSpan.smt2`、`QuadInterior.smt2`、`BrowserProtocol.smt2`、`WasmPlatform.smt2`，全部 `unsat`） | CI 与本地全绿 |

### 本地复现验证命令

```sh
make check                                      # 218 模块依赖边界 + 格式化
make test                                       # 全量单元测试 + Unicode 17 & 图像语料
make desktop                                    # 全量 GPU 像素回读 + 多窗口 + 示例冒烟
make formal TLA2TOOLS_JAR=/path/to/tla2tools.jar # 全部 90 个 TLA+ 模型
make formal-overlay formal-drag formal-styled-text formal-win32 formal-browser formal-wasm-platform formal-quad-border formal-shadow-span formal-quad-interior # Z3 SMT 证明（共 24 目标 / 25 项）
make bench                                      # 性能基准

# macOS 原生套件
make macos K_MACOS=k
make macos-desktop K_MACOS=k GFX_PACKAGE=/path/to/klang/packages/gfx

# 全量 WebAssembly (真实 Chromium 全栈 + Web Worker 池 + 113 套 WASI 核心与标准语料)
make wasm wasm-core

# Windows 原生 Win32 适配层测试
k --debug tests/win32_native.k
```

## 开源许可

本项目采用 [MIT 协议](LICENSE) 发布。Unicode 衍生属性表与一致性测试夹具遵循 [Unicode 许可协议](UNICODE-LICENSE.txt)。

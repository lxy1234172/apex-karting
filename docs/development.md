# 构建与测试

开发版本使用 Godot 4.7.1 Standard、GDScript 和兼容渲染器。运行时无需账户或游戏服务器。使用 Python 3.9+ 打包网页，运行游戏本身不需要 Python。

## 本地运行

```sh
git clone https://github.com/lxy1234172/apex-karting.git
cd apex-karting
godot --headless --path . --import
sh tests/run_headless.sh
```

开始驾驶可在 Godot 中打开 `project.godot`，按 F5 运行。导出前安装与引擎版本匹配的 Standard 导出模板。仓库不包含引擎、导出模板或预编译应用。

## 构建静态网页

```sh
python3 tools/build_web.py
python3 -m http.server 8000 --bind 127.0.0.1 --directory build/web
```

浏览器访问 [本机试玩页](http://127.0.0.1:8000/)。如果只下载了单线程模板，可指定 `GODOT_WEB_TEMPLATE` 为 `web_nothreads_release.zip` 的路径。可用 `GODOT` 指定引擎可执行文件。

构建脚本在临时目录导入项目并导出单线程 WebAssembly，复制启动页、字体、截图与许可文件，再将引擎压缩为 `index.wasm.bin`。引擎加载器只为这一个文件调用 `web/launcher.js` 中的解压函数。更新 Godot 版本时需检查加载器的变化。单独在编辑器执行 Web 导出不会完成网页打包。

将 `build/web/` 内的全部文件作为静态站发布即可。使用 HTTPS，按原字节提供 `.pck` 和 `.bin`，不要给 `index.wasm.bin` 手动加 gzip 响应头。网页使用 WebGL 2、WebAssembly、DecompressionStream 与浏览器本地存储。单线程版无需共享内存或跨源隔离。不要直接双击 HTML 文件启动。

## 桌面应用

安装 macOS 模板后可在 macOS 上执行以下命令。

```sh
mkdir -p build
godot --headless --path . --export-release macOS "build/APEX Karting.app"
```

## 代码位置

| 目录 | 主要内容 |
| --- | --- |
| `scripts/main.gd`、`scripts/interface.gd` | 驾驶会话、计时、视角、输入和菜单 |
| `scripts/kart_physics.gd`、`scripts/kart_tyre.gd` | 轮载、轮胎、驱动与后轴制动 |
| `scripts/kart/` | 车身、转向、手臂、手套与仪表 |
| `scripts/scenery/`、`scripts/track.gd` | 赛道和场外地标 |
| `web/` | 试玩页源码和实机图 |
| `tests/` | 独立无窗口测试脚本 |

## 中文字体

仓库已包含 [Noto Sans SC](https://github.com/google/fonts/tree/main/ofl/notosanssc) 的字体子集。增加界面文字后，使用上游变量字体和安装了 `fonttools[woff]` 的 Python 执行 `python3 tools/subset_font.py "/path/to/NotoSansSC[wght].ttf"`，再重新导入和导出。字体按 [SIL OFL 1.1](../licenses/OFL.txt) 分发。

## 回归测试

- `brake_stability.gd` 覆盖 864 组带刹入弯，以及直线停车、腾空再落地、单侧压路肩和砂石制动。它同时检查转向响应与减速效果。
- `scenery.gd` 检查四个场景的地面网格、天气、选车机位、发车位置和动画暂停。`guard_rail.gd` 比较实际护栏与碰撞边界。
- `tyre_dynamics.gd` 检查轮胎合力、热响应、坡道驻车和调校效果。`tuning.gd` 通过临时存档检查菜单、制动辅助和计时判罚。
- `european_circuits.gd` 通过正常物理和计时流程，用两种车型分别完成两条欧洲赛道的干地及雨地圈。
- `kart_model.gd` 验证两款车共 1,210 个姿势的手腕、肘部、转向拉杆、前轮角度、仪表和回放。
- `inspection.gd` 验证鼠标、键盘、手柄输入、相机范围、可见图层与退出后的视角恢复。
- `touch.gd` 检查双指转向和踏板、滑动换向、切换视角及暂停后释放按键。

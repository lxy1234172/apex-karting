# APEX Karting

**[在线试玩](https://apex-karting.lxy1234172.chatgpt.site/)** · [驾驶手册](docs/driving.md) · [构建与测试](docs/development.md) · [反馈问题](https://github.com/lxy1234172/apex-karting/issues)

一款用 Godot 4 制作的单人 3D 卡丁车计时游戏。沿着柳湾的灯塔冲过起跑线，去洛纳托的发卡弯练习晚刹车，或在雨中的亨克追赶自己最快一圈的幽灵车。

[![在浏览器里驾驶 Club 125](web/screenshots/kart.webp)](https://apex-karting.lxy1234172.chatgpt.site/)

## 第一圈

打开试玩页，点 **开始游戏**，选好赛道和车型后按 **Enter**。第一次正向越过起跑线后开始计时。新手可以从柳湾短道和青绿色的 Club 70 开始，熟悉线路后再试橙色的 Club 125。

| 操作 | 键盘 | 手柄 |
| --- | --- | --- |
| 油门 / 制动 | W / S | RT / LT |
| 转向 | A / D 或方向键 | 左摇杆 |
| 切换视角 / 救援 | V / R | X / Y |
| 暂停 | Esc | Start |
| 查看赛车 | 主菜单按 C | 主菜单按 X |

触屏设备请横屏驾驶，左右手可同时控制方向和踏板。推荐使用开启硬件加速、支持 WebGL 2 和流式解压的现代浏览器。无需登录，圈速、调校和幽灵车保存在当前浏览器中，清除网站数据会清除记录。

## 赛道

| 柳湾短道 · 587 m | 松岭赛道 · 849 m |
| --- | --- |
| ![柳湾的湖岸和红白灯塔](web/screenshots/bay.webp) | ![松岭雪峰下的缆车](web/screenshots/snow.webp) |
| **洛纳托 · 意大利 · 1,200 m** | **亨克 · 比利时 · 1,360 m** |
| ![洛纳托的钟楼和红瓦村镇](web/screenshots/italy.webp) | ![雨中亨克的矿井提升架](web/screenshots/rain.webp) |

柳湾和松岭是原创赛道。两条欧洲赛道根据公开平面图和场地资料手工绘制，路宽、高程、建筑与部分弯道经过简化。[查看资料来源和驾驶提示](docs/driving.md#赛道)

## 车库

| Club 70 · 风冷四冲程 | Club 125 · 水冷二冲程 |
| --- | --- |
| ![07 号卡丁车](web/screenshots/grid.webp) | ![27 号卡丁车的车尾和动力总成](web/screenshots/rear.webp) |
| ![驾驶位的手套与方向盘](web/screenshots/hands.webp) | ![第一人称带刹入弯](web/screenshots/turn.webp) |

- 两款车都采用刚性后轴和后轮制动。物理模拟每秒更新 120 次，分别计算四轮的载荷、抓地力和胎温。
- 按 **T** 调整终传齿比、制动力和主销后倾角，也可以直接套用短道、高速或雨地预设。制动辅助默认开启。
- 在计时赛中对比实时分段和最佳圈。想先熟悉操作，可以选自由练习。

## 开发与许可

使用 Godot 4.7.1 Standard 和 GDScript。克隆后运行 `godot --headless --path . --import` 初始化资源，执行 `sh tests/run_headless.sh` 运行回归。网页构建命令为 `python3 tools/build_web.py`。详见[开发说明](docs/development.md)。

本项目原创代码和素材采用 [MIT + NO CLAUDE 1.0](LICENSE)（`LicenseRef-MITNC-1.0`）。该协议包含针对 Anthropic 等特定主体的排除条款，属于源码可见许可。第三方组件各自保留原许可，见 [Godot Engine](licenses/Godot.txt)、[引擎第三方声明](licenses/Godot-Copyright.txt) 和 [Noto Sans SC 字体](licenses/OFL.txt)。

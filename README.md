# SkyDesk 晴窗 — Live Desktop Micro-Climate for macOS

> **不换壁纸、不抢主屏、零敏感权限。把真实的城市天气，变成活在 macOS 窗口边缘的微气候与物理玩具。**

- 纯原生 **Swift + AppKit + SwiftUI + CoreGraphics** 构建（打包仅 **~2.7 MB**，无 Electron / WebView）
- **完全免费开源**，已预置 Mac App Store 沙盒与隐私清单配置，可直接签名提交免费上架（¥0）

---

## 效果演示（Video & Screenshots）

<video src="./docs/media/skydesk-demo.mp4" controls width="100%"></video>

> 若浏览器未自动加载内嵌播放器，可直接点击查看：[docs/media/skydesk-demo.mp4](./docs/media/skydesk-demo.mp4)

| 飘雪积霜 · 窗口积雪 × 雪人 × 铲雪车 | 细雨微澜 · 隐形撑伞 × 窗口水花涟漪 |
| :---: | :---: |
| ![Snow Demo](./docs/media/snow.png) | ![Rain Demo](./docs/media/rain.png) |
| **晴朗阳光 · 丁达尔光束 × 棱镜分光** | **星月晴夜 · 星座连线 × 许愿流星** |
| ![Sunny Demo](./docs/media/sunny.png) | ![Night Demo](./docs/media/night.png) |

---

## 核心特性

### 1. 9 种全天候真实气象特效
- **飘雪积霜（Snow）**：景深分层雪花 + 前景六瓣冰晶；雪花落在桌面所有可见窗口顶部与 Dock 上沿，堆积成带高光棱线的圆润雪丘，雪深处还会凝结小冰棱。拖动/晃动或最小化窗口时，积雪会因惯性崩塌抖落。
- **细雨 / 雷阵雨（Rain & Storm）**：按真实风向风速斜落雨丝，砸中窗口顶部炸开微水花、扁椭圆水圈涟漪与垂挂水珠；雷暴带护眼低亮度边缘闪光与远景闪电剪影。
- **晴朗阳光 / 多云（Sunny & Partly Cloudy）**：太阳方位角随当地日照时间真实移动，日出日落前后自动进入「黄金时刻」暖琥珀色光影；投射柔和丁达尔光束、镜头光斑与悬浮金尘。
- **风起落叶（Wind & Leaves）**：支持**随季节自动 / 樱花 / 红枫 / 银杏**，叶片可停靠在窗口上沿，鼠标扫过或拖窗即被吹飞打旋。
- **星月晴夜（Clear Night）**：按真实月相渲染月海阴影月亮、闪烁十字星芒与流星。
- **轻雾 / 阴云（Fog & Cloudy）** + **未来 1 小时降雨前兆提醒**（没下雨但即将下雨时，桌面顶部浮现乌云与「记得带伞」柔和提示）。

### 2. 无打扰物理微互动与桌面小玩具
日常工作左键点击 **100% 零误触**，按住 **`Option (⌥) + 左键`** 或使用面板一键按钮即可玩转所有彩蛋：
- **窗口堆小雪人**：`Option + 点击` 窗口顶边就地堆出戴礼帽围巾的小雪人；拖窗会晃动，猛晃或关窗会翻跟头滚落。
- **抛物线打雪仗**：`Option + 点击` 空白处顺着鼠标甩动方向扔出雪球，可砸出雪堆或砸晃雪人。
- **召唤铲雪车 & 驯鹿雪橇**：在当前鼠标所在屏召唤红铲雪车沿窗口开过推雪，或让驯鹿雪橇划过夜空。
- **雨天隐形撑伞**：鼠标悬停雨中自动形成无形伞弧挡雨；快速左右摇鼠标抖落伞面水珠。
- **晴天棱镜分光**：鼠标移入头顶阳光，光标折射出七彩彩虹光谱。
- **晴夜星座连线**：鼠标靠近星空自动连成极简星座链；`Option + 点击` 发射金色许愿流星。

### 3. 零后端实时天气 &「我的城市 / TA 的城市」双城模式
- 内置 **46 个中国与全球热门城市** 本地词库，支持 **Open-Meteo 全球中英文城市在线搜索** 与 **`CoreLocation` 一键定位**。
- 顶部支持设置 **「TA 的城市」**，菜单栏一键切换查看另一个城市的实时桌面气候。
- 内置基于 `AVAudioEngine` 的 **程序化气象白噪音**（0 KB 外部音频素材），支持独立开关与音量调节。

### 4. 办公防打扰与极致性能
- **零敏感权限**：仅读取 `CGWindowListCopyWindowInfo` 窗口边界，**无需屏幕录制、辅助功能或输入监控权限**；自动计算 Z 序遮挡，被上层窗口挡住的边不会穿帮积雪。
- **投屏与截图自动隐身**（`window.sharingType = .none`）：飞书 / Zoom 共享屏幕或系统截图时，特效自动隐形。
- **全屏应用自动静默**：全屏看视频 / 演示 PPT 时自动淡出并暂停渲染（最大化桌面窗口不会误判）。
- **超低资源占用**：独立 `WeatherDrawLayer` 1× 缓存 + 预渲染雪花精灵贴图 + 聚合 `CGPath` 批绘制，三屏总物理内存仅 ~99 MB；支持 **低电量降频**、**息屏停摆**、**开机自动启动**（`SMAppService.mainApp`），暂停后 **0.0% CPU**。
- **全局快捷键**：`⌃⌥W`（Control + Option + W）一键隐藏/唤醒特效（避让浏览器/IDE `⌘⇧W`）。

---

## 本地编译与打包

需要 macOS 14.0+ 及 Apple Swift 工具链（Swift 5.9+ / 6.x）：

```bash
chmod +x Scripts/build_app.sh
./Scripts/build_app.sh
open SkyDesk.app
```

> 如需启用「开机自动启动」，建议将生成的 `SkyDesk.app` 拖入 `/Applications`（应用程序）文件夹后在偏好设置中开启。

---

## 上架 Mac App Store（免费 ¥0）

仓库 `AppStore/` 目录已备好完整沙盒与合规文件：
- `AppStore/SkyDesk.entitlements`（App Sandbox + Outgoing Network + Location）
- `AppStore/PrivacyInfo.xcprivacy`（Privacy Manifest，声明无广告追踪）
- 详细提交步骤见：[AppStore/APP_STORE_CHECKLIST.md](./AppStore/APP_STORE_CHECKLIST.md)

---

## 项目结构

```text
SkyDesk/
├── Package.swift
├── Scripts/build_app.sh                 # 一键编译 Release 并生成 SkyDesk.app + AppIcon.icns
├── AppStore/
│   ├── SkyDesk.entitlements             # Mac App Store 沙盒权限
│   ├── PrivacyInfo.xcprivacy            # Apple 隐私清单
│   └── APP_STORE_CHECKLIST.md           # 免费上架指引
├── docs/media/                          # 演示视频与效果截图
└── Sources/SkyDesk/
    ├── App/                             # 入口、状态协调、全局快捷键 (⌃⌥W)
    ├── Models/                          # 城市词库、天气与设置模型
    ├── Services/                        # Open-Meteo 天气服务、CoreLocation 定位
    ├── Tracking/                        # 零权限窗口几何与 Z 序遮挡追踪器
    ├── Effects/                         # 物理仿真引擎、CoreGraphics 渲染层与多屏管理
    ├── Audio/                           # AVAudioEngine 程序化白噪音合成器
    └── UI/                              # 菜单栏磨砂玻璃控制面板
```

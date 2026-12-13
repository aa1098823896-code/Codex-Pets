# Codex Pets · 三小只

[English（英文说明）](README.en.md)　·　[下载应用](https://github.com/aa1098823896-code/Codex-Pets/releases/download/v1.0.1/Codex-Pets-v1.0.1-macOS-arm64.zip)　·　[下载宠物包](https://github.com/aa1098823896-code/Codex-Pets/releases/download/v1.0.1/Codex-Pets-v1.0.1-Sprite-Packs.zip)　·　[27.5 秒演示视频](https://github.com/aa1098823896-code/Codex-Pets/releases/download/v1.0.1/Codex-Pets-v1.0.1-Demo.mp4)

桃桃云会送你一颗飞吻，蓝绒结会接住星星，墨衡会踏着祥云从桌面跑过。你可以把三只分别放在屏幕上，也可以带它们去星屿湾合奏。

![星屿湾暮色下，桃桃云、蓝绒结和墨衡的像素合照](QA/像素合照.png)

这是一个独立的个人项目。桌宠应用在 macOS（苹果电脑系统）上独立运行，另附 Codex（编程助手）本地宠物包。角色、动作、场景和声音都由代码生成。应用离线运行，无需登录或授予摄像头、麦克风权限。

## 选一种玩法

| 想做什么 | 从哪里开始 |
| --- | --- |
| 在桌面上和三只互动 | [下载苹果芯片版应用](https://github.com/aa1098823896-code/Codex-Pets/releases/download/v1.0.1/Codex-Pets-v1.0.1-macOS-arm64.zip)，解压后将 `三小只.app` 拖入「应用程序」 |
| 在 Codex 中选一只宠物 | 取用 [宠物包](https://github.com/aa1098823896-code/Codex-Pets/releases/download/v1.0.1/Codex-Pets-v1.0.1-Sprite-Packs.zip)，按[图集说明](宠物包/README.md)选择所需版本 |
| 给朋友演示 | 点小屋顶部的「演示模式」，或直接播放[带配乐的短片](https://github.com/aa1098823896-code/Codex-Pets/releases/download/v1.0.1/Codex-Pets-v1.0.1-Demo.mp4) |
| 研究实现或离线收藏 | [完整包](https://github.com/aa1098823896-code/Codex-Pets/releases/download/v1.0.1/Codex-Pets-v1.0.1-Complete.zip)含应用、源码、两种图集、视频和验收记录 |

桌面应用面向 Apple Silicon（苹果自研芯片）和 macOS 14 及以上系统，界面为简体中文。发行版使用本机临时签名，未经苹果公证，下载后系统可能拦截首次打开。也可以[从源码构建](#从源码构建)。[版本说明与文件校验值](https://github.com/aa1098823896-code/Codex-Pets/releases/tag/v1.0.1)

## 两套画风，同一组伙伴

| 像素艺术 · 默认 | 立体手办 |
| :---: | :---: |
| ![像素版挥手与跳跃](QA/像素图集预览.gif) | ![立体版挥手与跳跃](QA/立体图集预览.gif) |
| [看像素版完整图集循环](QA/像素图集全动作.gif) | [看立体版完整图集循环](QA/立体图集全动作.gif) |

每只可以从四组菜单中选择 **35 个动作**，还能传球、接球、合奏、被拎起和落地。点小屋顶部可随时切换画风。上表展示的是兼容图集中的动作片段。

| 伙伴 | 招牌动作 | 巡游 | 最爱的零食 |
| --- | --- | --- | --- |
| 桃桃云 | 桃花飞吻 | 乘云花雨 | 蜜桃软糖 |
| 蓝绒结 | 星环解码 | 星轨跃迁 | 星星饼干 |
| 墨衡 | 金印生辉 | 踏云巡游 | 青玉团子 |

<details>
<summary>看看星屿湾里的立体手办</summary>

![三只立体伙伴在星屿湾的合照](QA/立体合照.png)

</details>

## 第一次打开

**先摸摸桃桃云。** 点头顶、脸颊、脸中间、手、肚子和小脚，会看到不同反应。双击让它跳起来。拖动蓝绒结，轻轻放在同伴身边，它们会打招呼。快速松手，它会弹跳落地。

**去小剧场。** 点左上角「小剧场」，在 19.2 秒内点中或划过 12 颗落星。点「三重奏」让三只轮流领奏。声音默认关闭，点喇叭开启。小屋相机保存透明 PNG（无损图片），小剧场相机保存 3072 × 1728 的风景合照。相机只保存应用自己绘制的画面。

**只在窗口演示。** 「演示模式」暂时收起桌宠，动作、排排站、星星接力和合奏都在窗口内播放。点「结束演示」或关掉小屋，原来的桌宠回到原位。普通模式下，关闭小屋后桌宠继续陪伴。点菜单栏爪印可以重新打开小屋、暂时隐藏全部或退出应用。

同一用户重复打开 1.0.1 版只会唤回原来的窗口。升级前请先退出仍在运行的 1.0.0 版。应用不会注册开机自启。

| 桌面操作 | 效果 |
| --- | --- |
| 在头顶来回扫过，或按住约半秒 | 抚摸或拥抱 |
| 滚动，或按住 ⌥ 拖动 | 转身，松开后自动归正 |
| 捏合、按住 ⌘ 滚动，或使用小屋滑杆 | 三只同步缩放，范围为 50% 到 165% |
| 右键点宠物 | 快捷动作、画风和显示设置 |
| 点「向左跑」「向右跑」 | 前方有同伴时留出间距，空间太小就原地跑 |
| 点菜单栏爪印中的「鼠标穿透」 | 让点击落到桌宠后面的窗口，再点一次即可恢复 |

「星星接力」和「一起合奏」会临时叫齐三只，结束后恢复原有布局。已经隐藏全部桌宠时，合演只在小屋播放。合演中抓住一只可保留当前队形。「排排站」可以重新整理桌面。

## 从源码构建

在苹果芯片电脑上准备 Xcode Command Line Tools（苹果命令行开发工具），使用支持 macOS 14 或更高版本的开发环境。在终端运行以下命令。核心应用不依赖外部软件包。

```sh
git clone https://github.com/aa1098823896-code/Codex-Pets.git
cd Codex-Pets
Tools/build
open Build/三小只.app
```

`Tools/build` 会编译、临时签名并检查应用，产物都在 `Build/`。只有主动运行 `Tools/install-local` 才会同时安装应用和六个经典版宠物包，遇到不同内容的同名文件会停止。

### 代码地图

| 文件 | 可以从这里读到什么 |
| --- | --- |
| [PixelGrid.swift](Sources/PixelGrid.swift) · [PixelCloud.swift](Sources/PixelCloud.swift) · [PixelInk.swift](Sources/PixelInk.swift) | 逐像素绘制轮廓、表情、材质与姿态 |
| [PlushRig.swift](Sources/PlushRig.swift) · [Moheng.swift](Sources/Moheng.swift) · [Render.metal](Sources/Render.metal) | 立体模型、关节和着色 |
| [Motion.swift](Sources/Motion.swift) · [Companion.swift](Sources/Companion.swift) · [Nest.swift](Sources/Nest.swift) | 动作曲线、拖放物理、组合演出和桌面避让 |
| [DesktopLease.swift](Sources/DesktopLease.swift) · [Display.swift](Sources/Display.swift) | 单实例启动与显示刷新同步 |
| [Theater.swift](Sources/Theater.swift) · [Garden.swift](Sources/Garden.swift) · [Chimes.swift](Sources/Chimes.swift) | 小剧场、风景和程序合成的声音 |

### 验证与导出

应用用 Swift（原生开发语言）和 Metal（苹果图形接口）实现。动画按经过的时间计算姿态，并跟随窗口所在屏幕的刷新节奏。当前数据来自 60 Hz（每秒刷新次数）物理屏幕与每秒 120 次离屏测试。[完整验收记录](验收.md)列出了测试条件、数据与限制。

| 命令 | 用途 |
| --- | --- |
| `Tools/test-launch` | 在临时目录验证并发启动、跨目录唤回和异常退出恢复 |
| `Tools/verify` · `Tools/interactions` · `Tools/verify-audio` | 验证姿态、像素、互动、演示模式和离线声音 |
| `Tools/cadence` · `Tools/probe` | 前者做离屏定时测试。后者需要先退出桌宠，会短暂显示三个可穿透窗口并自动退出 |
| `Tools/refresh` · `python3 Tools/previews.py` | 重新绘制图集并生成动图，需要带 Pillow（图片编解码库）的 Python（脚本语言）环境 |
| `Tools/movie` · `Tools/bundle` | 先渲染带配乐的演示视频，再制作完整包。视频和逐只循环预览由发行页分发 |

图集和视频不参与应用启动。外部图集校验与方向盲测的补充工具不随仓库分发。已有的校验结果见 [QA（验收资料）](QA/)。

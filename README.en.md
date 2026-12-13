# Codex Pets · 三小只

[简体中文](README.md)　·　[Download the Mac app](https://github.com/aa1098823896-code/Codex-Pets/releases/download/v1.0.1/Codex-Pets-v1.0.1-macOS-arm64.zip)　·　[Codex pet packs](https://github.com/aa1098823896-code/Codex-Pets/releases/download/v1.0.1/Codex-Pets-v1.0.1-Sprite-Packs.zip)　·　[Watch the 27.5-second demo](https://github.com/aa1098823896-code/Codex-Pets/releases/download/v1.0.1/Codex-Pets-v1.0.1-Demo.mp4)

Meet three tiny desktop companions. A pink cloud blows kisses, a blue terminal catches stars, and a little guardian with a golden seal rides the clouds. Give each one a spot on your desktop or bring them together for a concert.

![Three pixel-art companions on the shore at sunset](QA/像素合照.png)

This is an independent community project. The native Mac app works offline and runs on its own. The optional pet packs let you use individual characters in a compatible Codex client. Code generates the characters, animation, scenery and sound.

## Two styles, three friends

| Pixel art · default | Sculpted toys |
| :---: | :---: |
| ![Pixel-art animation samples](QA/像素图集预览.gif) | ![Toy animation samples](QA/立体图集预览.gif) |
| [All sprite animations](QA/像素图集全动作.gif) | [All sprite animations](QA/立体图集全动作.gif) |

Each pet has 35 selectable actions in the app. The two loops above show a sample of the separate sprite packs. [See the sculpted trio together.](QA/立体合照.png)

## Try the app

Use an Apple Silicon Mac running macOS 14 or later. The interface is in Simplified Chinese. Unzip [the app](https://github.com/aa1098823896-code/Codex-Pets/releases/download/v1.0.1/Codex-Pets-v1.0.1-macOS-arm64.zip) and drag `三小只.app` into Applications. The release uses an ad hoc signature and has no Apple notarization. macOS may block a downloaded copy on first launch. You can also [build locally](#build-locally).

| In the app | What to do |
| --- | --- |
| 像素艺术 / 立体手办 | Switch between pixel art and sculpted toys. |
| 小剧场 | Visit the little theater. Catch 12 falling stars in 19.2 seconds, or play a trio. Sound starts off. |
| 演示模式 | Show everything inside the window. End the demo with 结束演示 or close the window to restore the desktop layout. |
| 排排站 | Line up the pets. |
| 退出三小只 | Quit from the paw menu in the menu bar. Closing the main window keeps the desktop pets running. |

Tap a head, cheek, hand, belly or foot for a different reaction. Double-click to jump. Drag gently to place a pet next to a friend or let go quickly to toss it. Scroll to turn a character, pinch to resize all three, or right-click a pet for quick actions. The camera button saves a rendered picture without using the system camera or capturing your desktop.

Version 1.0.1 shares one desktop session across copies. If you have 1.0.0 running, quit it before opening the new version.

## Build locally

Install Xcode Command Line Tools on Apple Silicon. The app uses Swift and Metal with no third-party package dependencies.

```sh
git clone https://github.com/aa1098823896-code/Codex-Pets.git
cd Codex-Pets
Tools/build
open Build/三小只.app
```

The build stays in `Build/`. Running `Tools/install-local` separately installs the app and the six classic pet packs under the current user. It stops if a different file or directory already occupies a destination.

| Command | Purpose |
| --- | --- |
| `Tools/test-launch` | Check concurrent launches, cross-copy reopen and recovery. |
| `Tools/verify` · `Tools/interactions` · `Tools/verify-audio` | Check poses, interactions, demo mode and offline audio. |
| `Tools/cadence` | Exercise the offscreen renderer at 120 updates per second. |
| `Tools/probe` | Measure real presentation timestamps. Quit the app first. This test briefly shows three desktop pets. |
| `Tools/refresh` · `python3 Tools/previews.py` | Export sprite sheets and preview loops using Python 3 with Pillow. |
| `Tools/movie` · `Tools/bundle` | Render the demo, then assemble a complete distribution. |

Rendering follows the display clock. The [test report in Chinese](验收.md) distinguishes physical 60 Hz measurements from offscreen 120 Hz tests.

[Release files and checksums](https://github.com/aa1098823896-code/Codex-Pets/releases/tag/v1.0.1) · [Choosing a pet pack](宠物包/README.md) · [Complete offline bundle](https://github.com/aa1098823896-code/Codex-Pets/releases/download/v1.0.1/Codex-Pets-v1.0.1-Complete.zip)

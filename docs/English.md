# LensPlay for macOS

Magnify a game window or any rectangular area to full screen on the same display. LensPlay uses ScreenCaptureKit and Metal, with a native Liquid Glass interface. It works independently of CrossOver. Compatibility varies by game.

**Apple silicon · macOS 26 or later · [Download DMG](https://github.com/rainxue070428/LensPlay/releases/download/v1.2.3/LensPlay-1.2.3-arm64.dmg) · [ZIP and SHA-256 checksums](https://github.com/rainxue070428/LensPlay/releases/tag/v1.2.3) · [中文](../README.md)**

Version 1.2.3 includes [window presets and temporary calibration](Calibration.md). Choose 单指针映射 and press Control + Option + C in full screen. Use arrows to adjust the click position, Option + arrows for larger steps, Shift + arrows for scale, and 0 to reset. Press the same shortcut to resume play. Corrections expire when you exit full screen.

The app UI is in Chinese. Version 1.2.3 is ad hoc signed and has not been notarized by Apple. If macOS cannot verify the developer, check the download source and checksum and review [Apple’s guidance](https://support.apple.com/en-us/102445). Do not proceed if the checksum differs or macOS detects malware.

1. Open the DMG and drag LensPlay to Applications. Eject the disk and launch the installed copy.
2. Allow Screen Recording in System Settings. Video stays on your Mac. LensPlay does not record audio, save captured frames to disk or send them to a server.
3. Choose 单指针映射 for pointer mapping (requires Accessibility) or 游戏原生 for games with relative mouse input or their own cursor (no Accessibility permission needed).
4. Click 选取窗口 and select a visible window, or click 框选区域 and drag around the game. Press Esc to cancel selection.
5. Press **Control + Option + X** to exit. Change the shortcut in the 退出全屏 row before starting.

拉伸铺满 stretches the image. 等比铺满 fills the display with a center crop. 完整显示 fits the entire image with black bars. If a rebuilt version still requests access, remove the old LensPlay entry in Privacy & Security, select the installed copy, then restart it.

To build on an Apple silicon Mac with Xcode and macOS 26 SDK or later, run `./build.sh` from the repository root and open `build/LensPlay.app`.

[Report a problem](https://github.com/rainxue070428/LensPlay/issues/new?template=bug.yml) · [MIT license](../LICENSE)

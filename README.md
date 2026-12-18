# LensPlay

**[下载 DMG · 1.2.3](https://github.com/rainxue070428/LensPlay/releases/download/v1.2.3/LensPlay-1.2.3-arm64.dmg)**　[下载 ZIP](https://github.com/rainxue070428/LensPlay/releases/download/v1.2.3/LensPlay-1.2.3-arm64.zip)　[版本记录](CHANGELOG.md)　[English](docs/English.md)

Apple 芯片 Mac · macOS 26 或更新版本 · [MIT](LICENSE)

**把 Mac 上的游戏窗口或任意屏幕选区实时放大到全屏。** 当 CrossOver 游戏只能以窗口模式运行时，可以保留游戏原来的分辨率，让 LensPlay 负责全屏显示和鼠标坐标换算。

LensPlay 使用 Swift、ScreenCaptureKit 和 Metal，主界面采用 macOS 原生 Liquid Glass。画面只在本机处理，不保存视频，不采集音频。

![LensPlay 主界面，可选择窗口或区域、画面比例、鼠标模式和退出快捷键](docs/LensPlay.png)

## 1.2.3

单指针模式下，macOS 负责移动系统指针。LensPlay 在点击时换算落点，并在目标程序收到移动或拖动时换算窗口内坐标。系统指针位于原窗口之外时，部分游戏可能无法显示悬停高亮。

单指针映射依据九种实测窗口规格提供可关闭的[窗口预设微调](docs/Calibration.md#窗口预设微调)。

LensPlay 还支持[窗口适配预设和临时鼠标校准](docs/Calibration.md)。选择「单指针映射」，在主界面点「调整参数…」，或全屏按 **⌃⌥C** 调节。退出全屏后自动清空修正值。

## 下载与安装

1. 推荐下载上方的 **DMG**。打开后将 LensPlay 拖到「应用程序」，推出磁盘映像，再从「应用程序」启动。也可以下载 ZIP，解压后移动 LensPlay.app。两种格式任选一种即可，无需 Xcode。
2. 更新前先退出旧版。只保留一份常用的应用副本，避免给不同路径的副本重复授权。
3. 本版使用本机临时签名，没有 Developer ID 签名，未经 Apple 公证。首次打开可能出现开发者无法验证的提示。请先确认下载来源并核对校验值。仅在信任此应用时，按 [Apple 安全打开 App 指引](https://support.apple.com/zh-cn/102445) 在「系统设置 → 隐私与安全性」中对 LensPlay 单独选择「仍要打开」。校验不符或系统提示恶意软件时，请停止安装。

<details>
<summary>如何校验下载文件</summary>

从 [GitHub 发布页](https://github.com/rainxue070428/LensPlay/releases/tag/v1.2.3) 下载 [SHA256SUMS.txt](https://github.com/rainxue070428/LensPlay/releases/download/v1.2.3/SHA256SUMS.txt)，与安装包放在同一目录。打开终端，进入下载目录，按实际下载的格式运行对应一行。

```sh
grep 'arm64.dmg$' SHA256SUMS.txt | shasum -a 256 -c -
grep 'arm64.zip$' SHA256SUMS.txt | shasum -a 256 -c -
```

文件名后显示 `OK` 表示该文件与清单一致。校验值无法替代开发者身份验证或 Apple 公证。

</details>

## 第一次使用

1. 打开 LensPlay.app，点右上角「授权屏幕录制」。在「系统设置 → 隐私与安全性 → 屏幕与系统音频录制」中允许 LensPlay，按系统提示退出并重新打开。应用只在本机处理画面，不录制文件、不采集声音，游戏声音仍由原应用播放。
2. 「单指针映射」需要额外点按「授权辅助功能」，在「系统设置 → 隐私与安全性 → 辅助功能」中允许 LensPlay。此权限用于在全屏期间将当前屏幕的鼠标事件坐标换算回原画面。若游戏使用相对鼠标、锁定视角或自己绘制光标，选「游戏原生」即可，无需辅助功能权限。
3. 让游戏以窗口模式运行，整个窗口放在同一块屏幕上，先把游戏置顶，再切到 LensPlay。选好画面比例和鼠标模式。
4. 点「选取窗口」，再点游戏。若想去掉标题栏、黑边或同时显示多个游戏子窗口，点「框选区域」，拖出游戏画面范围后松开。选择阶段可按 Esc 或点右键取消。
5. 默认按 **Control + Option + X** 返回。点主界面「退出全屏」右侧的按键可录制组合键或 F1–F20，Esc 取消录制。建议避开系统或游戏已经使用的按键。设置会自动保留。

若主快捷键被其他软件占用，应用会提示换键。全屏时还会尝试注册备用键 **Control + Option + Command + X**。若备用键也被占用，可用 Command + Tab 切换到其他应用，或通过程序坞重新打开 LensPlay。

## 怎样设置

| 场景 | 推荐选项 | 效果 |
| --- | --- | --- |
| 希望铺满屏幕并看见全部 UI | 拉伸铺满 | 无黑边，人物或圆形可能变宽或变窄 |
| 保持比例并铺满 | 等比铺满 | 居中裁切，上下或左右边缘的按钮可能不可见 |
| 需要完整地图或菜单 | 完整显示 | 保留比例，剩余区域填黑 |
| 菜单、策略、模拟经营 | 单指针映射 | 只显示系统指针，点击和拖动坐标按画面比例换算 |
| 第一人称视角、游戏自行绘制光标 | 游戏原生 | 直接透传输入，不修改相对移动或约束鼠标 |

## 兼容性和常见问题

- 1.1 移除了放大层自己绘制的箭头和十字，旧设置会自动切换到单指针映射。使用单指针映射和完整显示时，黑边内的点击不会传给游戏。
- 游戏原生模式不修正绝对坐标，适合锁定视角的游戏。如果游戏自己绘制光标，同时又显示系统箭头，可在游戏设置里关闭软件光标。使用相对鼠标、直接读取硬件位置或限制鼠标范围的游戏可能与单指针映射不兼容。
- 窗口模式会跟踪窗口位置。若窗口改变尺寸、被其他普通窗口遮挡或关闭，放大会停止。区域模式始终显示选定的屏幕位置，窗口移动后需重新框选。切换桌面、显示器配置变化或睡眠也会结束放大。
- 屏幕采集和 Metal 显示可能引入少量延迟。受保护内容、独占渲染、某些鼠标捕获方式和不同 CrossOver 游戏的表现可能不同。若窗口模式画面黑屏、停住或漏掉弹窗，可先试框选区域。屏幕刘海仍会遮住相应位置的像素。
- 更新、重新编译或移动后如权限失效，请在系统设置中重新选择对应的 LensPlay.app。若旧版同名条目已打开但新版仍提示未授权，请移除旧条目后用加号添加当前的 LensPlay.app，退出并重新打开。

## 卸载

退出 LensPlay，在「系统设置 → 隐私与安全性」撤销录屏和辅助功能授权，然后将应用移到废纸篓。

## 从源码构建

需要 Apple 芯片 Mac、macOS 26 或更高版本，以及带 macOS 26 或更新 SDK 的 Xcode。构建脚本不依赖第三方库。

```sh
git clone https://github.com/rainxue070428/LensPlay.git
cd LensPlay
./build.sh
open build/LensPlay.app
```

构建脚本默认输出到 `build/LensPlay.app`，也可以把目标应用路径作为第一个参数传入。更新前请退出旧版。如果打算长期使用，建议把应用移到「应用程序」文件夹后再授权。

## 测试

```sh
mkdir -p build
swiftc Sources/Geometry.swift Tests/GeometryTests.swift -o build/GeometryTests
./build/GeometryTests
swiftc Sources/Geometry.swift Sources/PointerMapping.swift Tests/PointerMappingTests.swift -o build/PointerMappingTests
./build/PointerMappingTests
```

几何测试覆盖窗口适配、标题栏裁切、临时校准、三种缩放方式、横竖屏、负坐标和正反向坐标换算。另用独立测试窗口验证过窗口点选、区域框选、点击、拖动、焦点和退出快捷键。具体 CrossOver 游戏、外接显示器和长时间运行的帧率尚未验证。

## 反馈与贡献

[报告故障](https://github.com/rainxue070428/LensPlay/issues/new?template=bug.yml) · [提出建议](https://github.com/rainxue070428/LensPlay/issues/new?template=feature.yml) · [参与贡献与打包](CONTRIBUTING.md) · [隐私说明](docs/PRIVACY.md)

报告兼容性问题时，请注明 macOS 版本、游戏名称、CrossOver 版本、画面比例、鼠标模式及复现步骤。如果附上截图，请先遮挡个人信息。

## 许可证

[MIT License](LICENSE) © 2026 rainxue070428

# 参与 LensPlay

[报告问题](https://github.com/rainxue070428/LensPlay/issues/new?template=bug.yml) 时请说明版本、显示器、目标游戏、画面比例、鼠标模式及复现步骤。请先遮挡截图里的账户、路径和私人内容。功能想法可用 [建议表单](https://github.com/rainxue070428/LensPlay/issues/new?template=feature.yml)。

## 本地开发

在 Apple 芯片 Mac 上安装包含 macOS 26 或更新 SDK 的 Xcode，按 [README](README.md) 构建。应用无第三方运行时依赖。提交时请保留可复现的测试步骤，避免提交二进制、用户设置和签名材料。

| 文件 | 负责的功能 |
| --- | --- |
| Sources/Controller.swift、Selection.swift | 权限、应用切换、窗口和选区 |
| Sources/Renderer.swift、Session.swift | ScreenCaptureKit 采集与 Metal 渲染 |
| Sources/Geometry.swift、PointerMapping.swift | 画面与鼠标的双向坐标换算 |
| Sources/Interface.swift、Shortcut.swift | 控件与快捷键 |

```sh
./build.sh
swiftc Sources/Geometry.swift Tests/GeometryTests.swift -o build/GeometryTests
./build/GeometryTests
```

如改动了输入或渲染，请实际点选窗口、框选区域并测试点击和拖动。检查黑边、裁切边界和多显示器偏移。验证快捷键、切换应用、目标关闭时都能退出，且退出后鼠标恢复正常。自动化几何测试不能代替这一步。

## 制作发行包

仅打包 DMG 时需要 Python 3 和 dmgbuild。使用隔离环境，在仓库根目录运行下列命令。

```sh
python3 -m venv .venv
source .venv/bin/activate
python -m pip install dmgbuild==1.6.5 ds-store==1.3.1 mac-alias==2.2.2
./package.sh
(cd dist && shasum -a 256 -c SHA256SUMS.txt)
```

打包脚本从 Info.plist 读取版本，在临时目录重新构建，测试并验证签名，输出 DMG、ZIP 和校验清单至 dist/。它不会上传文件、申请开发者证书或进行公证。

发布前更新 Info.plist、README 的下载链接和 CHANGELOG。挂载 DMG，确认 Applications 快捷方式有效、应用签名可验证且内容与解压的 ZIP 一致。用对应源码提交创建版本标签和 GitHub Release，附上三份文件并注明签名状态。已发布的安装包如需改动，请使用新版本号。

贡献按仓库的 [MIT 许可证](LICENSE) 发布。

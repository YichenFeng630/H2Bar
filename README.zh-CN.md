<img src="docs/icon.png" width="96" alt="">

# H2Bar

[English](README.md) | 简体中文

H2Bar 是一款轻量的 macOS 菜单栏系统监控工具，可查看内存、CPU、GPU 和电池状态。它以尽量少占用资源为设计目标：后台约占单个 CPU 核心的 0.04%，内存 13 MB 起，App 体积不到 500 KB。

名字取自 H₂，即氢气，氢是最轻的元素。

![浅色和深色模式下的面板](docs/panel-zh.png)

*图中为示例数据。玻璃效果需要 macOS 26，更早的系统使用普通模糊背景。*

## 功能

- 菜单栏显示内存占用，内存压力升高时变为橙色或红色
- 内存构成，以及占用内存最多的 5 个进程
- 内存、CPU、GPU 最近一小时的曲线
- 电池电量，以及预计剩余续航或充满时间
- 玻璃面板，透明度可调
- 支持英文和简体中文

H2Bar 不联网，也不需要管理员权限。

## 安装

需要 Apple 芯片的 Mac 和 macOS 14 或更高版本。目前在 macOS 27 上完成测试，欢迎反馈在其他版本上的使用情况。

1. 从 [Releases](../../releases/latest) 下载 `.dmg`，将 H2Bar 拖入“应用程序”。
2. 打开 H2Bar。由于 App 未经苹果公证，首次启动会被 macOS 阻止，点击“完成”。
3. 前往“系统设置 > 隐私与安全性”，向下滚动并点击“仍要打开”。此操作只需进行一次。

### 从源码编译

只需安装命令行工具（`xcode-select --install`）：

```sh
./build.sh
open build/H2Bar.app
```

## 性能

读取一次内存数据只需几微秒，而重绘一次菜单栏数字需要 7 至 9 毫秒。因此 H2Bar 只在数值有明显变化时才重绘，测试中 CPU 时间因此减少了 64%。

进程和电池数据仅在面板打开时读取，屏幕休眠时停止全部活动。App 使用 Swift 和 AppKit 编写，没有第三方依赖。

以上数据在 Apple M5 上测得。如需查看本机的内存占用，可运行 `footprint $(pgrep -x H2Bar)`。

## 说明

已用内存的计算方式与活动监视器一致。macOS 会主动利用空闲内存，因此占用百分比较高并不代表异常，以颜色反映的内存压力为准更可靠。

## 参与贡献

欢迎提交 issue 和 pull request。如需添加语言，请复制 `Resources/en.lproj` 并翻译其中的文本，再将该语言加入 `Info.plist` 的 `CFBundleLocalizations`。

## 许可证

[MIT](LICENSE)

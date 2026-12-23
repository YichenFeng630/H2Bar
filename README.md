<img src="docs/icon.png" width="96" alt="">

# H2Bar

English | [简体中文](README.zh-CN.md)

H2Bar is a lightweight system monitor for the macOS menu bar. It covers memory, CPU, GPU and battery, and is designed to use as few resources as possible: about 0.04% of one CPU core in the background, memory from 13 MB, and an app size under 500 KB.

The name comes from H₂, hydrogen, the lightest element.

![The panel in light and dark mode](docs/panel-en.png)

*Shown with sample data. The glass effect requires macOS 26; earlier versions use a standard blur.*

## Features

- Memory usage in the menu bar, colored orange or red when memory pressure rises
- Memory breakdown and the five processes using the most memory
- One-hour history for memory, CPU and GPU
- Battery level with the estimated time remaining or time to full charge
- Glass panel with adjustable transparency
- English and Simplified Chinese

H2Bar works offline and does not require administrator rights.

## Installation

Requires a Mac with Apple silicon and macOS 14 or later. Testing so far has been on macOS 27; reports from earlier versions are welcome.

1. Download the `.dmg` from [Releases](../../releases/latest) and drag H2Bar to Applications.
2. Open H2Bar. macOS blocks the first launch because the app is not notarized by Apple. Click **Done**.
3. Go to **System Settings > Privacy & Security**, scroll down, and click **Open Anyway**. This is only needed once.

### Building from source

Only the Command Line Tools are required (`xcode-select --install`):

```sh
./build.sh
open build/H2Bar.app
```

## Performance

Reading memory statistics takes a few microseconds, while redrawing the menu bar item takes 7 to 9 milliseconds. H2Bar therefore redraws only when the value has changed noticeably, which reduced CPU time by 64% in testing.

Process and battery data are read only while the panel is open, and all activity stops when the display sleeps. The app is written in Swift and AppKit without third-party dependencies.

Figures were measured on an Apple M5. To check memory use on your own Mac, run `footprint $(pgrep -x H2Bar)`.

## Notes

Used memory is calculated the same way as in Activity Monitor. macOS makes use of available memory by design, so a high percentage does not by itself indicate a problem. Memory pressure, shown by the color, is the better indicator.

## Contributing

Issues and pull requests are welcome. To add a language, copy `Resources/en.lproj`, translate the strings, and add the language to `CFBundleLocalizations` in `Info.plist`.

## License

[MIT](LICENSE)

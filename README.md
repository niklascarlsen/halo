# Halo

A menu bar app that makes the window you work in stand out from the rest. What it does, and for which apps, is up to you.

Needs macOS 27 or later. Developed on macOS 27.2.1, with no known issues.

## Install

```sh
brew install --cask niklascarlsen/tap/halo
```

Or download the zip from the [latest release](https://github.com/niklascarlsen/halo/releases/latest), unzip it and move Halo to Applications. Halo updates itself.

## Features

- **Dimming.** Every window but the one in front is dimmed.
- **Apps never dimmed.** Pick apps whose windows always stay bright.
- **Wallpaper.** Dim it too, or leave it bright.
- **Translucent windows.** A window with opacity below 100 % shows whatever is behind it, so how it looks depends on which windows happen to be there. Pick those apps and Halo shows your wallpaper through them instead. Needs Accessibility access.
- **Shortcuts.** Dim more, dim less, and turn Halo on and off. None are set at first; set them in Settings.

## Performance

Measured on an M4 Pro MacBook Pro with a 5120x1440 screen, as a share of one CPU core: under 1 % when nothing on screen changes, 1-3 % on average during normal work, and about 15 % while switching between windows twice a second or dragging one without a pause. How it was measured, and how to measure it yourself, is in [docs/testing.md](docs/testing.md#measuring-performance).

## Build from source

Needs Xcode 27 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
scripts/build-app.sh --install
```

## License

MIT

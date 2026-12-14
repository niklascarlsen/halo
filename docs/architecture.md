# How Halo works

Halo places windows of its own among other apps' windows and keeps them in place:

- **Dim overlay** ([`App/Dimming/`](../App/Dimming/)): one per screen, translucent black, right below the focused window.
- **Backing** ([`App/Backing/`](../App/Backing/)): one below every window of the apps under Settings > Wallpaper, showing the desktop picture behind that window.

## The frame

Most of the work happens in one pass, `AppDelegate.frame()`:

```text
read the window list -> place the backings -> place the dim overlays -> flush
```

1. Read every on-screen window, front to back (`WindowEntry.onScreen`). This is the main cost.
2. Put each backing right below its window (`BackingTracker`).
3. Put each screen's overlay right below its top window, and cut out the windows of "Apps Never Dimmed" (`Dimmer`).
4. Show the changes at once (`CATransaction.flush`).

`FrameLoop` decides when the frame runs: on every display refresh while something happens (a click, a shortcut, an app or window changing), otherwise four times a second. In between, the window server wakes it when a window opens, closes, moves or changes order (`WindowEvents`). Idle, this costs about 0.4 % of one CPU core, measured on 2026-12-08 on an M4 Pro MacBook Pro with one screen. The frame does not run at all while Halo is off, while the screens sleep, or while another user's account is in use on the Mac (fast user switching).

Why things are done the way they are is in [macos-behavior.md](macos-behavior.md).

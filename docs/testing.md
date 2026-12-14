# Testing

## Unit tests

`swift test --package-path Core` runs the tests of `HaloCore`, one suite per type in `Core/Sources/HaloCore`. Logic that can be tested without the screen belongs in `Core`, with a test.

## Checks against the live screen

The terminal needs Screen Recording and Accessibility permission, so screenshots and the window list show what is on screen. Never move or close windows someone works in; ask before running anything that takes the screen.

| Tool | What it checks |
| --- | --- |
| [`tools/e2e/check-stack.swift`](../tools/e2e/check-stack.swift), run with `swift` | Prints the front of the window stack and checks that every window of a backed app (the lowest of a window and its child windows) has its backing right below it with the same frame, and that Halo has no stray windows. Exits non-zero on a problem. |
| [`tools/e2e/order-loops.sh`](../tools/e2e/order-loops.sh) | Brings test windows to the front (plain, and covered by a child window), opens and closes Mission Control, returns to the app in front, then runs `check-stack` and looks for logged order loops. Takes the screen for about 40 s. |
| [`tools/e2e/test-window.swift`](../tools/e2e/test-window.swift) | A window of its own to test against, optionally with a child window. |
| [`tools/e2e/compare-images.swift`](../tools/e2e/compare-images.swift) | Whether a backing shows the right part of the wallpaper (capture both windows with `screencapture -x -o -l<id>`; usage in its header). |
| [`tools/e2e/drag-test.swift`](../tools/e2e/drag-test.swift) | Moves a window and measures how far its backing pokes out. |
| [`tools/e2e/reaction-time.swift`](../tools/e2e/reaction-time.swift), run with `swift`, optionally with a number of seconds | How long after other windows change Halo's windows follow, for changes with no app or input event (Mission Control from a hot corner or `open -a "Mission Control"`). Start it, then make the change. Results from 2026-12-08 in its header. |

For a test window with a backing, open a new window of an app chosen under Settings > Wallpaper, and close it afterwards. Settings changed for a test (wallpaper, appearance) must be restored with the same options; `NSWorkspace.setDesktopImageURL` with the screen's old `desktopImageOptions` does it.

The window sharing picker of a video call comes up from a few lines of Swift: `SCContentSharingPicker.shared`, `isActive = true`, `present(using: .window)`, in an app with a run loop. Quitting the app leaves the picker up; cancel it with its Cancel button.

A shortcut can be pressed with a `CGEvent` key down and up posted to `.cghidEventTap`. For the F keys the flags must include `.maskSecondaryFn` besides the modifiers, as a real keyboard sends; without it Halo's shortcuts did not fire (2026-12-10). Whether one fired shows in the dimmed pixels of a test window.

Mission Control can be driven with `open -a "Mission Control"` (it toggles cleanly), or with a synthesized vertical dock swipe for the trackpad gesture (no tool for it in this repository): macOS 27.2.1 needs the IOHID payload appended to the `CGEvent` data, as in jurplel/InstantSpaceSwitcher's `event_serialize.c`. Synthesized `⇧⌘Space` sometimes closed Mission Control at once and opened another app's window. A ScreenCaptureKit stream at 60 fps with the window list logged per frame shows a transition frame by frame. Have the backed app active, or its windows fly flat.

## Order loops

Halo watches itself for one kind of bug: ordering one of its windows again and again while no other window changes, because the window server will not put it where Halo wants it. An app that covers its window with a child window caused one (fixed by `WindowGroup`); others may still. After 10 such looks in a row (2.5 s idle) Halo logs an error once, naming the windows involved (`OrderLoop`, orders recorded in `OverlayWindow`), so a bug report's diagnostics show it. Nothing is logged while there is no loop; none was in the week to 2026-12-10. Error messages are kept, so they can be read afterwards:

```sh
/usr/bin/log show --last 1d --predicate 'subsystem == "com.niklascarlsen.halo" AND eventMessage BEGINSWITH "order loop"'
```

## Measuring performance

What feels slow or blinks is judged by eye, then measured:

- CPU: `top -l 4 -s 5 -pid $(pgrep -x Halo) -stats pid,cpu,csw`, idle and with activity, compared on the same Mac. Idle cost is finer read as CPU time over a minute with nothing on screen changing: `ps -o time= -p $(pgrep -x Halo)` before and after `sleep 60`. Measured: 1-2 % idle (1.1 % at first, 2.0 % on 2026-12-07 with a terminal in front), 0.4 % since the window server's events replaced polling the window ids (2026-12-08; over a minute, `ps -o time=` before and after reads finer than `top`), about 4.5 % with a focus switch every 2 s, under 0.1 % turned off.
- Where the time goes: `sample $(pgrep -x Halo) 10`.
- Memory: `footprint $(pgrep -x Halo)`. Measured: about 36 MB.
- In fixed situations, the same on every Mac: [`tools/perf/scenarios.sh`](../tools/perf/scenarios.sh) opens test windows of its own and measures Halo and WindowServer while idle, switching between windows and dragging one: with Halo not running, to know what WindowServer does without it, and with the windows and desktop dimmed, the windows only, the test app never dimmed and with the desktop picture behind it. For comparing versions or a change on one Mac; takes the screen for about 14 minutes. Measured on 2026-12-14 on an M4 Pro MacBook Pro driving a 5120x1440 screen, macOS 27.2.1, Halo at 64edb99:
  - Idle: Halo 0.7 % of one core, 1.0 % with the desktop picture; WindowServer 0.7 %, against 0.5 % without Halo.
  - Switching twice a second: Halo 15 %, 19 % with the desktop picture; WindowServer 12-14 %, against 6 % without Halo. Each switch moves the dimming, which the window server draws.
  - Dragging: Halo 13-14 %, 16 % with the desktop picture; WindowServer 39-41 %, and 39 % without Halo, so Halo adds at most 2 points there.
  - Whether the desktop is dimmed, or the test app never is, changed none of the figures by more than a point.
  - Resident memory: 76 MB, 80 MB with the desktop picture.
- Over a working session: [`tools/perf/session.sh`](../tools/perf/session.sh) logs the CPU % of Halo and WindowServer from `ps -o time=` every 10 s, with the app in front, takes a `sample` when Halo goes over 5 %, and prints the figures below when stopped (`--summary` prints them for an earlier log). Measured on 2026-12-10 on an M4 Pro MacBook Pro driving a 5120x1440 screen, with backed apps, while other apps were running a simulator and UI tests:
  - Normal work, 56 minutes: Halo 3.1 % of one core on average, median 1.3 %, 95th percentile 14 %, highest 28 %; WindowServer 16 % on average. Halo's peaks came with windows opening and moving, and most of their time went to reading the window list (`WindowEntry.onScreen`).
  - Moving and switching windows all the time, 24 minutes: Halo 4.4 % on average, median 2.7 %, 95th percentile 14 %; WindowServer 18 %.
  - Resident memory (`ps -o rss=`, which counts more than `footprint`): about 70 MB, and about 120 MB after Settings was opened, where it stayed.
  - Not measured: a Mac with a Retina screen only, or several screens.
- What Halo does frame by frame: the debug log (`place`, `dimming below window`, `flight`, `landed`).
- Timing on screen: a ScreenCaptureKit recording at 60 fps compared with the desktop picture, as in [macos-behavior.md](macos-behavior.md).

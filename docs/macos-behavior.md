# What macOS does that Halo depends on

Measured on macOS 27.2.1 (build 26B131) between 2026-11-16 and 2026-12-10, on an M4 Pro MacBook Pro. Another release of macOS 27 may behave differently: after an update, check again what a change depends on. Each section says what macOS does, what Halo does about it, and what was tried and did not work, so it is not tried again.

## Private functions

| Function | What for | Without it |
| --- | --- | --- |
| `_AXUIElementGetWindow` | The window id of an Accessibility window | No backings |
| `CGWindowListCreate` | Just the window ids, cheaply, every 2 ms while something happens, and 30 times a second while idle without the events below | Changes wait for the next frame |
| `SLSRegisterNotifyProc`, `SLSRequestNotificationsForWindows` | Window server events for windows created, destroyed, moved, resized, ordered, shown and hidden (`WindowEvents`) | Halo polls the window ids 30 times a second while idle |
| `SLSManagedDisplayGetCurrentSpace`, `SLSSpaceGetType` | Whether a screen shows a full screen app | Full screen Spaces get dimmed |
| `SLSCopyAssociatedWindows` | A window's child windows | The overlay can fight a child window (below) |

All are looked up at runtime (`PrivateSymbol`, or `dlsym` on SkyLight in `Spaces` and `WindowGroup`). A linked function that a macOS update removed would keep Halo from launching at all; looked up, only what needs it stops, and Halo logs an error naming it. They also keep Halo out of the Mac App Store, as does the sandbox (below).

## App Sandbox and the Mac App Store

The Mac App Store requires the App Sandbox. Tested with a sandboxed build on 2026-12-07: the window list, global mouse events and a listen-only event tap work; asking for Accessibility does not add the app to the list in System Settings, and added by hand it counts as trusted, but every Accessibility call to another app fails with -25204 (cannot complete). The desktop picture in a folder of the user's could not be read either. So a sandboxed Halo could only dim.

## Accessibility

- The Accessibility grant belongs to the signature it was given to. After local builds moved from Apple Development to Developer ID on 2026-12-08, the switch in System Settings stayed on, but tccd denied the new build (`AUTHREQ_RESULT: authValue=0, authReason=5`) and flipping the switch changed nothing; `tccutil reset Accessibility com.niklascarlsen.halo` and asking again gave a grant that works. A second copy with the same bundle id (an old test build) also showed up in tccd's lookups, so remove such copies.
- `AXIsProcessTrusted` lags one change behind the switch in System Settings > Privacy & Security > Accessibility. Measured on 2026-12-08 by flipping the switch by hand while comparing tccd's `TCCDEvent: type=Modify` log lines with Halo's: the first switch on was not seen, the next switch off read as granted and the switch on after it as taken back, and later changes were missed, also by a freshly launched Halo. The `com.apple.accessibility.api` distributed notification arrives with every change. Whether a keyboard event tap with `.defaultTap` can be created follows the switch: Halo saw off and on within 80 ms of tccd's log, and creating the tap shows no prompt (`AccessibilityAccess`).
- An Accessibility call waits for the app to answer, and an app coming forward is busy: a terminal took 60-100 ms to answer `AXWindows` then. Done on the main thread it held up the frame loop, and the backing followed a window coming forward about 85 ms late (5 frames of the window behind showing through its blur). Queries run on `BackingTracker.accessibilityQueue`.
- `AXObserverAddNotification` waits for the app like any other accessibility call. Measured on 2026-12-08 with a backed test app stopped by `kill -STOP` while Halo launched: registering its app notifications on the main thread held the main thread for 9 s. On the accessibility queue the main thread stayed free, and with a 1 s messaging timeout (`AXUIElementSetMessagingTimeout` on the system-wide element) the queue was free again after about 6 s.
- Apps report `AXWindows` only for the current Space, so backed windows are scanned again on Space changes and activation; otherwise windows on other Spaces at launch would never be backed.

## Ordering windows

- Ordering a window below a child window puts it below the whole group, the child and its parent. Some apps cover their window with a child window of the same frame (`AXSystemDialog`). The dimmer kept ordering itself right below that child, landed below the parent instead, between it and its backing, and the backing was put back: four times a second idle and every frame while busy, for as long as such an app was in front (2.4 % CPU idle, a redraw each time). The overlay now goes below the lowest window of the top window's group (`WindowGroup`), asked once per top window because the call waits for the window server (about 1 ms when it is busy).
- `SLSAddWindowToWindowMovementGroup` with another app's window as parent returns success but does nothing, so the window server cannot move a backing along with its window.
- Windows that join all Spaces float above a full screen app and cannot be ordered below its windows, so the dimmer skips screens whose current Space is a full screen one (SkyLight type 4, about 30 µs per screen and frame).
- Another app's window ordered below a full screen app's window lands in front of it, also one that does not join all Spaces: a backing ordered below a full screen terminal window four times a second stayed in front and covered it with the desktop picture (seen on 2026-12-09, with `AXFullScreen` set as Globe-F does). So backings hide while their window is on a screen that shows a full screen app.

## Quitting an app

An app quit with ⌘Q fades its windows out in the window list, from alpha 1 to about 0.0002 in a little over 0.2 s, and they stay listed until it exits. Measured on 2026-12-12 with Mail, quit after switching to another app and back, polling the window list every 4 ms: macOS activated the app behind and raised its windows above the dim overlay at the tail of the fade, with Mail's window still listed at an alpha between 0.006 and 0.0001 for another 40-100 ms. Halo took the faded window for the top window and ordered the overlay back above the app behind, then below it once the window was gone, which showed as the dimming blinking. A window under 5 % alpha no longer counts (`WindowStack.minimumAlpha`); with that, the overlay went below the app behind once and stayed. Quit without switching first, the window left the list before the next app was activated.

## Noticing changes

- Mission Control from a hot corner or a key without modifiers sends Halo no app or input event. At the idle rate of four frames a second a backing stood out around a shrinking window. Polling just the window ids 30 times a second (`CGWindowListCreate`) caught it within 33 ms, but was 1.0 of Halo's 1.3 s of CPU a minute while idle.
- The window server reports window changes to any process that asks (`SLSRegisterNotifyProc`), measured by registering every type from 0 to 2000 and logging them while test windows were opened, raised, moved and closed. Types 1325 and 1326 (a window created, destroyed; 12 bytes, the window id at byte 8) come for every window. Types 806 (moved), 807 (resized), 808 (ordered), 815 (shown) and 816 (hidden), 4 bytes holding the window id, come only for the windows listed with `SLSRequestNotificationsForWindows`, and each call replaces the last list. The first event came within 4 ms of the action. Woken by them instead of polling, Halo used 0.26 s of CPU a minute idle, and woke for a window of another app moving or appearing behind every other window.
- Halo's own windows send these events on every frame it orders them, so they are ignored, or the frame loop would keep itself running.
- A translucent window that has just come forward shows the window it came forward from through its blur until its backing follows. While something happens Halo therefore watches the window ids every 2 ms and orders backings at once on a change (`BackingTracker.follow`). An order still takes effect about 7 ms after the flush, so this shortens the blink to one frame or none, but cannot rule it out.

## Sharing a window

- The system's picker for sharing a window, as a video call opens it (`SCContentSharingPicker`), is drawn by Control Center: a header at layer 499, a blur at layer -1, and a `WindowHighlightOverlay` in the layer of app windows, there from the moment the picker is up. It moves every window 40 points down to make room for its header.
- It takes the front window under the pointer by its frame alone: with Halo on, hovering any window behind the focused one highlighted the whole screen, the frame of Halo's dim overlay, and offered no button to share. An overlay of its own in front of every window did the same with `ignoresMouseEvents` and with `sharingType` `.none`. So Halo hides its dim overlay while a Control Center window is in the app windows' layer (`SharingPicker`); measured with a test app opening the picker and the pointer moved over the windows.
- A screenshot of a window (⇧⌘4, then Space) is not taken in by the overlay: over a dimmed window behind the focused one it took that window alone, undimmed. A whole-screen capture through ScreenCaptureKit, as a video call sharing the screen makes, and a screen recording (`screencapture -v`) show the dimming and the backings as the screen does. Checked on 2026-12-10.

## Status items

Status items of an `LSUIElement` app show up only when it runs from a bundle, not as a bare executable.

macOS hides a menu item's image by default, in status menus too: an `exclamationmark.triangle` set as `image` did not show, with or without a subtitle, an action or a symbol configuration. `preferredImageVisibility = .visible` shows it. Seen on 2026-12-08 in a test status menu built against the macOS 27 SDK.

## Desktop pictures

- There is no notification for a changed desktop picture. `WallpaperWatcher` compares the settings, and which picture a dynamic one shows, every 2 s and when the appearance changes.
- macOS keeps showing a desktop picture whose file was moved or deleted after it was chosen, but `desktopImageURL` still returns the old path. Halo cannot read it then: backings stay clear on that screen (black made a translucent terminal look opaque) and the menu warns.
- Dynamic wallpapers (`.madesktop`) resolve through `desktopImageURL` to a multi-picture HEIC in `~/Library/Application Support/com.apple.mobileAssetDesktop`. Its XMP tags `apple_desktop:apr|solar|h24` say which picture shows (`DynamicWallpaper`). The "Automatic / Dynamic / Light (Still) / Dark (Still)" choice is the `style` option in the wallpaper store (`WallpaperStore`, `~/Library/Application Support/com.apple.wallpaper/Store/Index.plist`). Solar ones use the sun at the time zone's `zone.tab` place, as macOS does without Location Services. Verified on screen: apr in both appearances, Big Sur (solar). Not verified: h24.

## Translucent windows and their edges

- An app's own opacity and blur settings, such as a terminal's, are what make a backing needed: through them the windows behind show.
- The edge highlight of a translucent window shows its blurred backdrop up to about 16 px in. A backing reaching the edge made the corners glow in wallpaper colors where another window surrounds them. Keeping the backing 16 px inside everywhere fixed that, but showed windows hidden behind the edge as a dark band. So the band opens only where a window behind continues outside, and only where no window in between covers it; otherwise a window with the same frame right behind showed as a dark ring while a larger one further back continued outside (`EdgeBand`, `BackingShape`).
- Behind the focused window the desktop picture shows undimmed at any dim level, by design; only the edge is dimmed. The backing's outer 6 px are dimmed and fade out over about 12 px more, reaching about 40 px in at the corners where the glow is strongest (an inner shadow, `BackingWindow.dimLayer`); otherwise the corners glow against the dimmed desktop. A uniform 22 px band also hid the glow but read as a dark frame. Shadow paths fill with the nonzero rule, so the ring is built with `CGPath.subtracting`, not even-odd.
- Measured corner radii: WezTerm with `window_decorations = "RESIZE"` 11 (`BackingShape.wezTerm`), a document window with a toolbar 16. Other apps get 16 (`BackingShape.standard`). To measure one, capture the window alone (`screencapture -o -l<id>`), read the radius from the corner's alpha and add a case to `BackingShape.of(bundleID:)`.
- On 2026-12-08 the corners of Chrome, Activity Monitor, Clock and a plain titled `NSWindow`, with or without a toolbar, were identical to each other and a little tighter than the 16 of the standard shape: clear for 15 px along the top row against 18, and 1 px less in the rows below. Compared pixel by pixel with backings of standard shape, the backing never showed outside its window; on a window with the tighter corner it stops up to 3 px short in the corner, inside the 16 px edge band that shows the window behind anyway. So the standard shape fits translucent apps that were not measured, and measuring each terminal with its default settings would add nothing: Terminal, iTerm2, Ghostty, Kitty and Alacritty are opaque until someone sets an opacity.
- While WindowManager animates a window with a blurred translucent background, the window server sometimes draws it flat, with nothing behind it (a magenta window behind did not show): for one app whenever it was not the active app, for another even when it was. Nothing Halo puts behind a window can show then.

## Dragging

A backing trails a dragged window by about 1.5 frames: Halo learns the frame from the window list, and its change shows a frame later.

- `MotionPrediction` moves each edge ahead by its speed. Outward edges lead at most the band width, so a wrong guess never pushes the backing out of the window (it keeps out of the whole band while moving). Inward edges (trailing, shrinking) lead twice as far, which only widens the band.
- At a turn the content still ended up past the leading edge (wallpaper over the window behind, up to 30 pt at 2000 px/s). So the edges ahead keep further in by their speed times `BackingTracker.reversalLag` (1.5 frames, tunable). That widens the strip of the window behind showing through the edge at speed (mean 36 to 54 pt beyond the band at 2000 px/s).
- The window list repeats a frame now and then mid-drag. A window counts as resting only after 50 ms unchanged (`restDelay`); otherwise the backing snapped to full size at the stale spot, poking out by a whole step. Speed is measured across the repeats.
- Measured with real mouse drags of a window over a translucent terminal, back and forth at 500, 1000 and 2000 px/s, comparing each recorded frame with the desktop picture: the wallpaper shows past the edge only in the first frame of a motion, whose speed is not known yet (15 pt at 2000 px/s). With `drag-test.swift`: no overlap at 600 px/s, a few samples at 1500 px/s, mostly the first frame of a motion. Halo logs every placement at debug level (`place <id> <frame> insets t l b r`).

## Mission Control, App Exposé and show desktop

- WindowManager animates the windows itself, and the window list reports the animated frames. Its own windows tell what it is doing (`WindowManagerActivity`).
- Show desktop (`ShowDesktopOverlay`, layer 18) slides windows off at hundreds of points per frame and moves the backings along in step. Halo setting their frames fought that (backings replayed the path about 0.25 s late), so Halo leaves them be.
- Mission Control: the Spaces bar (layer 14) is up from the first frame of the trackpad gesture until the windows are back. The `ExposeShieldWindow` (layer 19) comes as the windows start to move with a shortcut or hot corner, but only once the fingers let go with the gesture; leaving with the gesture takes it down as the windows start back. Transient windows are hidden about 0.3 s after the shield comes and fade back in as the windows start back; `.managed` would make each backing its own "Halo" thumbnail.
- Following the animated frames left backings about 5 frames behind, stray patches of wallpaper over other windows (worst during the gesture, which has no shield). So backings stay where they are, hidden while their window is away and shown the moment it is back (`BackingTracker.holdBackWhileAway`); a window that stops elsewhere gets its backing 0.1 s later. Thumbnails sit over the desktop, so a window's own blur shows the wallpaper meanwhile.
- All backings are hidden the first frame WindowManager's windows are up, ahead of the windows moving: a backing left as a window shrank away stood out as undimmed wallpaper against the dimmed desktop.
- The gesture sends no mouse or key event, only Dock control events (`CGEvent` type 30, HID type 23) that a listen-only event tap sees (`ActivityMonitor.watchKeysAndGestures`); without them Halo noticed up to 250 ms late. A shortcut without modifiers, a hot corner or `open -a "Mission Control"` wake it through the window server's events for the Dock's windows, or without them the window ids changing, within 33 ms.
- The Dock's full-screen layer-20 window is the Dock itself (it shows when the hidden Dock is revealed), not a sign of Mission Control.
- A window flying back over another shows that window through its blur until it lands, as without Halo.
- Tried and dropped: making a translucent terminal opaque during the animation (a setting its config reacts to); it looked worse.
- The dimmer's cutouts cannot follow the animated frames, and dropping them made windows blink, so meanwhile the overlay goes whole below the lowest undimmed window. With "Dim wallpaper" off it dims nothing meanwhile.

## Minimizing into the Dock and back

The window list reports the bounds of the warped window, and a backing following them left undimmed wallpaper at the window's old place (invisible at 0 % dim). So the backing is hidden for the whole flight (`Flight`, `BackingTracker.isFlown`). Measured on terminal windows of 820x500 and 2514x1348:

- `⌘M` (`ActivityMonitor.onMinimizeShortcut`) comes about 0.2 s before the warp; it hides the backing of the topmost window in the list, or of its parent when that is a child window (an app covering its window with one minimizes the parent with it). Asking the frontmost app for its focused window missed windows that had just opened or come forward.
- A large window is first warped inside its own frame, so the list shows no change until well into the flight; a small one is pulled down as a whole. `SystemAnimation.mayBegin` catches the rest from the frames: any edge leaving its resting frame with no mouse button down, or a resize moving opposite edges, never when the app reported an Accessibility move or resize (its own changes, or Rectangle's through it; a report arriving a moment late ends the supposed flight).
- Coming back, the window is listed from mid-flight and the warp keeps drawing about 0.1 s after the list shows it landed: the backing returns `Flight.landingTime` (0.2 s) after the window is exactly back at its resting frame.
- Dead ends: Accessibility calls to the app block until the warp is done. `AXWindowMiniaturized`, `AXWindowDeminiaturized` and `AXMinimized` change only at the end. Window tags (bit 60 minimized, bit 34 animating) are exact through `SLSGetWindowTags`, but only with Screen Recording permission, which Halo lacks; `SLSWindowQueryWindows` answers without it but updates only at the end. A process started from the terminal has the terminal's Screen Recording permission and sees constant bounds during the warp, where Halo sees the warped ones: test Halo started with `open`.
- Halo logs `flight`, `landed` and `minimize shortcut` at debug level; streaming the log while reproducing by hand is how the last cases were found.

## Settings window

- A toolbar tab of an `NSTabViewController` whose items are not in `toolbarSelectableItemIdentifiers` takes a click only on its symbol: the symbol's button ends at the tab's middle, so a click there, between symbol and label, does nothing, and a tool that clicks by keyboard at the middle of what it labels could not switch tabs. Measured on 2026-12-08 and again on 2026-12-10 with synthetic clicks at the middle of each tab: none switched with the selectable list emptied, all four did with the system's own selection. The system's selection marks the tab with accent-colored text on an accent-colored background, hard to read on glass. Keeping the tabs selectable and clearing the selection does not help: the `.prominent` style shows only on a selected or non-selectable item. Changing which items are selectable while the toolbar lays out crashed AppKit (an exception adding constraints in `NSToolbarItemViewer`). What works: no selectable items, the selected one `.prominent`, and a local mouse-down monitor that selects the tab whose item (the view AppKit reports as a button labeled like the tab) contains the click.

# Halo - agent notes

Halo is a macOS menu bar app that dims everything but the focused window, and puts the desktop picture behind translucent windows so other windows never show through them. What it does for users is in [README.md](README.md); how it works and why is in [docs/](docs/). Read the doc for the part you change before changing it.

## Layout

- `App/`: the app, one folder per concern (`App`, `Accessibility`, `Backing`, `Dimming`, `Settings`, `Windows`), and `Resources/` with the asset catalog. One type per file, named after it.
- `Core/`: the Swift package `HaloCore`: pure logic with no live window or accessibility state, and its unit tests. Logic that can be tested without the screen goes here.
- `project.yml`: the Xcode project, generated with XcodeGen. `Halo.xcodeproj` is not checked in; change settings, Info.plist keys and signing here.
- `Resources/AppIcon.svg`: the icon's source, one group per layer. After changing it, run `swift scripts/render-icon.swift Resources/AppIcon.svg App/Resources/AppIcon.icon`, which builds the Icon Composer document.
- `scripts/`: building and releasing. `tools/e2e/`: checks against the live screen; `tools/perf/`: what Halo costs, in fixed situations and over a working session ([docs/testing.md](docs/testing.md)).
- `docs/`: [architecture.md](docs/architecture.md) (how Halo works), [macos-behavior.md](docs/macos-behavior.md) (what macOS does that the code depends on, and what did not work), [testing.md](docs/testing.md), [releasing.md](docs/releasing.md).

## Commands

```sh
swift test --package-path Core                                # unit tests, must pass
swift format --in-place --recursive App Core scripts tools    # format
swift format lint --strict --recursive App Core scripts tools # must be clean
scripts/build-app.sh --install                                # build (Release, version 0.0.0), install to ~/Applications, relaunch
NOTARY_PROFILE=<name> scripts/release.sh 0.1.0                # notarize and publish a GitHub release (docs/releasing.md)
/usr/bin/log stream --level debug --predicate 'subsystem == "com.niklascarlsen.halo"'
```

xcodebuild logs "IDERunDestination: Supported platforms for the buildables in the current scheme is empty" on every build; the build is not affected.

## Rules

- Zero warnings (Swift 6 strict concurrency; `project.yml` makes warnings errors) and a clean lint.
- Halo is in English only, also on a Mac set to another language; there is no string catalog.
- Private macOS functions are looked up at runtime with `PrivateSymbol` (or `dlsym`, as in `Spaces` and `WindowGroup`), never linked, so a macOS update that removes one cannot keep Halo from launching.
- No App Sandbox: it blocks following other apps' windows through Accessibility. This also rules out the Mac App Store.
- Accessibility calls to other apps wait for them to answer: run them on `BackingTracker.accessibilityQueue`, never on the main thread.
- New knowledge about how macOS behaves goes into [docs/macos-behavior.md](docs/macos-behavior.md), with how it was measured.
- Local builds are signed with the project's Developer ID identity, like releases, so both share one Accessibility grant; the grant is tied to the signature, and an ad hoc signature loses it on every rebuild.
- Installing Halo restarts it, which makes the dimming blink. Checks that bring windows forward, open Mission Control or move the mouse take the screen of the person you work for: ask before running them. Never move or close their windows; use `tools/e2e/test-window.swift`.
- Sending anything outside the Mac (notarization and releases included) needs their go-ahead.

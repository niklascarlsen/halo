# Releasing

## Make a release

From a clean `main`:

```sh
NOTARY_PROFILE=<name> scripts/release.sh <version>
```

The script runs the tests and the lint, builds Halo at that version, signs it with Developer ID, has Apple notarize it and zips it. Then it writes `appcast.xml` for the update and uploads the zip and the appcast to a GitHub release tagged `v<version>`, and updates the Homebrew cask.

## What the script needs

- Xcode and XcodeGen.
- The "Developer ID Application" certificate in the keychain.
- A notarytool profile, created once with `xcrun notarytool store-credentials <name>`.
- `gh` logged in. The repository must be public, or no one else can download the release.
- A clone of [niklascarlsen/homebrew-tap](https://github.com/niklascarlsen/homebrew-tap) next to this repository, or at `TAP_DIR`. The script fills in [`scripts/halo.rb`](../scripts/halo.rb) and pushes it to the tap as `Casks/halo.rb`, so `brew install --cask niklascarlsen/tap/halo` installs the new version.
- The private Sparkle key in the login keychain. Without it no update can be signed for the versions already installed, so keep a backup elsewhere. Its public half is `SUPublicEDKey` in [`project.yml`](../project.yml). Sparkle's tools are in `build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/` after a build: `generate_keys -p` prints the keychain's public key, which must match, and `generate_keys -f <file>` imports a backup on a new Mac. The first time, `generate_appcast` asks for access to the key: choose Always Allow.

## How updates work

Halo checks `releases/latest/download/appcast.xml` in the background with Sparkle and asks before installing. Each release replaces the appcast. A local build has version 0.0.0 and never checks.

To try an update without publishing: build two versions as `release.sh` does, zip the newer, run `generate_appcast --download-url-prefix http://127.0.0.1:<port>/` on its folder and serve the folder with `python3 -m http.server <port> --bind 127.0.0.1`. Then run `defaults write com.niklascarlsen.halo SUFeedURL http://127.0.0.1:<port>/appcast.xml` and `defaults delete com.niklascarlsen.halo SULastCheckTime`, and open the older version: it offers the update. Delete `SUFeedURL` afterwards.

## After a macOS update

Halo is developed on the macOS version named in the [README](../README.md), the one [macos-behavior.md](macos-behavior.md) was measured on. On a new version, use Halo as usual and run the checks in [testing.md](testing.md). Fix what changed, write down what macOS now does in `macos-behavior.md`, raise the version in both places, and release.

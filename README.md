# Aurora Starfield

A native macOS screen saver inspired by the radial motion of early starfield screen savers. An original procedural field uses a deep navy background, pale blue stars, amber accents, and depth-dependent trails. All graphics are drawn at runtime.

## Build and install

Open `AuroraStarfield.xcodeproj` in Xcode and build the AuroraStarfield target. Or run:

```sh
xcodebuild -project AuroraStarfield.xcodeproj -scheme AuroraStarfield -configuration Release -derivedDataPath .build build
```

Open `.build/Build/Products/Release/AuroraStarfield.saver` in Finder and choose installation for the current user. Select **Aurora Starfield** in System Settings under Screen Saver. To uninstall, remove the bundle from `~/Library/Screen Savers` after selecting another saver.

## First milestone

- [x] Build an arm64 screen saver bundle from a clean checkout.
- [x] Load the packaged principal class in macOS and check that it draws and animates.
- [ ] Preview the installed saver in System Settings and exit with normal input.

The Release build passed on Apple Silicon with macOS 27.2.1 and Xcode 27.2. The universal arm64/x86_64 bundle passed strict signature verification. An AppKit harness loaded the packaged principal class and verified that two 640 × 400 frames changed after advancing the animation. The System Settings installation and exit check is pending.

The project uses the macOS ScreenSaver and AppKit frameworks with no third-party dependencies. macOS 14 or later is the deployment target.

## Pull requests

Branch from current `main`, push the topic branch, and open a focused PR using the template. Review the diff against the acceptance criteria, document the evidence and gaps, and integrate with a merge commit once checks pass or the owner accepts a documented exception. Roll back by opening a PR that reverts that merge commit, then rebuild and verify the applicable revision if an installed saver is affected.

See [AGENTS.md](AGENTS.md) for the standing project rules.

# Aurora Starfield

A native macOS screen saver inspired by the radial motion of early starfield screen savers. An original procedural field uses a deep navy background, pale blue stars, amber accents, and depth-dependent trails. All graphics are drawn at runtime.

## Build from source

Use a Mac with Xcode and its macOS SDK installed. The saver targets macOS 14 or later. It uses AppKit and ScreenSaver and has no third-party dependencies.

- **Xcode** — Open `AuroraStarfield.xcodeproj`, select the **AuroraStarfield** scheme, and choose **Product → Build**. Reveal the `.saver` bundle under **Products** in Finder.
- **Terminal** — From the repository root, run:

  ```sh
  xcodebuild -project AuroraStarfield.xcodeproj \
    -scheme AuroraStarfield -configuration Release \
    -derivedDataPath .build build
  ```

The Terminal build writes `.build/Build/Products/Release/AuroraStarfield.saver`. Check the local ad hoc signature before installing:

```sh
codesign --verify --strict .build/Build/Products/Release/AuroraStarfield.saver
```

If signature verification reports Finder metadata, rebuild in a local folder outside iCloud Drive. The repository contains the source and build instructions. Build output stays local.

## Install, preview, and remove

1. Double-click `AuroraStarfield.saver` in Finder and choose installation for the current user.
2. Open System Settings and search for **Screen Saver**. Select **Aurora Starfield** to see the inline preview. On macOS 27.2.1, open **Wallpaper → Screen Saver…**.
3. Click **Done** to close the inline preview. Move the pointer or press a key to dismiss the full-screen saver during normal use. macOS controls when the saver starts automatically and whether a password is required afterward.

To replace an earlier build, select another screen saver, then open the new bundle in Finder. To uninstall, select another saver and move `AuroraStarfield.saver` from `~/Library/Screen Savers` to the Trash.

## How it works

- **Perspective** — Each star has a position and depth. As its depth decreases, its projected point moves outward from the center, grows, and brightens. Stars respawn at the far plane after passing the near plane.
- **Trails and color** — AppKit draws each star and a short line toward its deeper projected position. A weighted palette gives most stars cool tones with occasional amber accents.
- **Animation** — The view requests a 60 Hz update interval and advances by elapsed time. It caps the elapsed step to limit jumps after a stall and uses fewer stars in the preview.
- **Reduce Motion** — When enabled in macOS Accessibility settings, the stars stay in place and trails are hidden. About a quarter of the visible stars are picked when the still field first appears. They take turns in a shuffled order. Each star fades out completely, stays dark for 250 ms, and fades back to its original brightness at the same rate. A random pause of 50 ms to 3 seconds follows full recovery before the next star begins. After all visible members of the subset have had a turn, the order is shuffled again. A new still field appears at randomly selected intervals of 90 to 210 seconds. The outgoing and incoming fields crossfade over the same four seconds, with individual star fades paused during the crossfade.

`Sources/AuroraStarfieldView.swift` contains the renderer and animation lifecycle. `Sources/Info.plist` identifies the principal class that macOS loads from the bundle.

## First milestone

- [x] Build an arm64 screen saver bundle from a clean checkout.
- [x] Load the packaged principal class in macOS and check that it draws and animates.
- [x] Preview the installed saver in System Settings and close it with Done.

The Release build passed on Apple Silicon with macOS 27.2.1 and Xcode 27.2. The universal arm64/x86_64 bundle passed strict signature verification. An AppKit harness loaded the packaged principal class and verified that two 640 × 400 frames changed after advancing the animation. System Settings on macOS 27.2.1 recognized the signed bundle installed in the current user’s Screen Savers folder, displayed changing starfield frames in its inline preview, and returned to Wallpaper when Done was clicked.

The project uses the macOS ScreenSaver and AppKit frameworks with no third-party dependencies. macOS 14 or later is the deployment target.

## Pull requests

Branch from current `main`, push the topic branch, and open a focused PR using the template. Review the diff against the acceptance criteria, document the evidence and gaps, and integrate with a merge commit once checks pass or the owner accepts a documented exception. Roll back by opening a PR that reverts that merge commit, then rebuild and verify the applicable revision if an installed saver is affected.

See [AGENTS.md](AGENTS.md) for the standing project rules.

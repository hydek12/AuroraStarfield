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

1. If you downloaded a release ZIP, unzip it first. Double-click `AuroraStarfield.saver` in Finder and choose installation for the current user.
2. Open System Settings and search for **Screen Saver**. Select **Aurora Starfield** to see the inline preview. On macOS 27.2.1, open **Wallpaper → Screen Saver…**.
3. Click **Done** to close the inline preview. Move the pointer or press a key to dismiss the full-screen saver during normal use. macOS controls when the saver starts automatically and whether a password is required afterward.

To replace an earlier build, select another screen saver, then open the new bundle in Finder. To uninstall, select another saver and move `AuroraStarfield.saver` from `~/Library/Screen Savers` to the Trash.

## How it works

- **Perspective** — Each star has a position and depth. As its depth decreases, its projected point moves outward from the center, grows, and brightens. Stars respawn at the far plane after passing the near plane.
- **Trails and color** — AppKit draws each star and a short line toward its deeper projected position. A weighted palette gives most stars cool tones with occasional amber accents.
- **Animation** — The view requests a 60 Hz update interval and advances by elapsed time. It caps the elapsed step to limit jumps after a stall and uses fewer stars in the preview.
## Reduce Motion

Turn on **System Settings → Accessibility → Display → Reduce motion** to use a still starfield with no trails. To use the still field independently of macOS, open **Screen Saver Options** for Aurora Starfield, check **Always use Reduce Motion in Aurora Starfield**, and click **Done**. With the checkbox off, Aurora Starfield follows the macOS setting. When Reduce Motion is on in macOS, the checkbox is disabled and the still field is always used.

- **Single-star twinkles.** Up to a quarter of the visible stars are selected, with at least 24 points between them and more space on larger displays. One star at a time brightens, gains a soft halo, and settles back to its usual brightness. A random pause of 50 ms to 3 seconds separates turns, and the order is reshuffled after each round.
- **Field crossfades.** Every 25 to 45 seconds, about 10% of the visible stars are replaced. The outgoing stars fade out over four seconds while the same number of new stars fade in at the same rate. The other stars keep their positions and brightness. Twinkling pauses during the transition and resumes with a spaced subset of the updated field.
- **Rare constellation reveals.** A 1% chance per crossfade brings in one of the 88 IAU constellations, chosen uniformly. Each figure spans a randomly selected 17–21% of the usable shorter screen edge and appears at a random spot with space for its label and clearing. Soft blue lines connect the stars in the catalog’s traditional figure, with the constellation name just below. Both fade in and out with the figure. Up to three background stars can stay near the edge of each clearing, with the figure and label kept clear. Twinkles stay outside the patch. Each visible constellation has a 5% chance to linger through the next crossfade. A new figure can appear in a separate patch, with at most three visible at once. The background returns when a figure leaves. A large figure can take more than the usual 10% of visible stars so its full shape fits.
- **Rare astronomical objects.** A separate 0.5% chance per crossfade reveals a small, unlabeled illustration. Only constellations carry name labels. The catalog includes all eight planets and five recognized dwarf planets, plus spiral, elliptical, irregular, and merging galaxies and a gravitational lens. Deep-field objects are procedural illustrations inspired by Hubble observations. Each object has a 25% chance to linger through the next crossfade. [NASA planet and dwarf planet list](https://science.nasa.gov/solar-system/planets/) · [Hubble examples](https://science.nasa.gov/missions/hubble/hubble-observes-cosmic-contortions/)

Constellation figures use projected star positions from the BSD-licensed d3-celestial line data. The IAU defines the constellation regions, while the illustrated figures follow the source catalog. Both parts of Serpens are included as one constellation. [IAU constellation list](https://www.iau.org/IAU/Astronomy-FAQs/Constellations.aspx) · [Pinned source data](https://github.com/ofrohn/d3-celestial/blob/7e720a3de062059d4c5400a379146a601d9010e0/data/constellations.lines.json) · [License](Sources/ConstellationDataLicense.txt)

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

# Aurora Starfield

A native macOS screen saver inspired by the radial motion of early starfield screen savers. An original procedural field uses a deep navy background, pale blue stars, amber and soft green accents, and depth-dependent trails. All graphics are drawn at runtime.

## Build from source

Use a Mac with Xcode and its macOS SDK installed. The saver targets macOS 14 or later. It uses AppKit and ScreenSaver and has no third-party dependencies.

- **Xcode** — Open `AuroraStarfield.xcodeproj`, select the **AuroraStarfield** scheme, and choose **Product → Build**. Reveal the `.saver` bundle under **Products** in Finder.
- **Terminal** — From the repository root, run:

  ```sh
  xcodebuild -project AuroraStarfield.xcodeproj \
    -scheme AuroraStarfield -configuration Release \
    -derivedDataPath .build build
  ```

The Terminal build writes `.build/Build/Products/Release/AuroraStarfield.saver`. Check the local ad hoc signature before installing.

```sh
codesign --verify --strict .build/Build/Products/Release/AuroraStarfield.saver
```

If signature verification reports Finder metadata, rebuild in a local folder outside iCloud Drive.

## Install, preview, and remove

1. If you downloaded a release ZIP, unzip it first. Double-click `AuroraStarfield.saver` in Finder and choose installation for the current user.
2. Open System Settings and search for **Screen Saver**. Select **Aurora Starfield** to see a diagonal preview. The upper-left half shows the outward-moving starfield and trails, and the lower-right half shows the still field. The chooser preview pauses the flight animation when the saver is set to use reduced motion. During full-screen use, the selected motion mode fills the display. You can also look under **Wallpaper → Screen Saver…**.
3. Click **Done** to close the inline preview. Move the pointer or press a key to dismiss the full-screen saver during normal use. macOS controls when the saver starts automatically and whether a password is required afterward.

To update Aurora Starfield, select another screen saver, then open the new bundle in Finder. To uninstall, select another saver and move `AuroraStarfield.saver` from `~/Library/Screen Savers` to the Trash.

## How it works

- **Perspective** — Each star has a position and depth. As its depth decreases, its projected point moves outward from the center, grows, and brightens. Stars respawn at the far plane after passing the near plane.
- **Trails and color** — AppKit draws each star and a short line toward its deeper projected position. Both fields share a weighted palette. About 8.3% of ordinary stars are amber and 6.7% are soft green. Trails, halos, and twinkle rays use the star’s own color.
- **Animation** — The view requests a 60 Hz update interval and advances by elapsed time. It caps the elapsed step to limit jumps after a stall and uses fewer stars in the preview.

## Reduce Motion

Aurora Starfield uses the still starfield when **System Settings → Accessibility → Display → Reduce motion** is enabled. To use the still field with that macOS setting off, select Aurora Starfield in Screen Saver settings, open **Options…**, check **Always use Reduce Motion in Aurora Starfield**, and click **Done**. **Cancel** discards changes.

**Options…** stays available in Screen Saver settings whether the checkbox is on or off. When macOS Reduce Motion is on, the checkbox is disabled and the still field is always used. When macOS Reduce Motion, the override, and the tour are all off, the saver uses the outward-moving starfield and trails.

About 0.5% of ordinary stars appear soft red in the still field. Red stars never twinkle.

### Still Field Tour

In **Options…**, check **Run Still Field Tour** and click **Done**. The active saver uses the still field regardless of the macOS Reduce Motion setting. The tour starts shortly after the saver opens and crossfades to a new exhibit about every eight seconds, cycling through the constellations and astronomical objects. Turn the tour off to return to the usual motion setting and, in the still field, the ordinary rare reveal odds.

- **Single-star twinkles.** Up to a quarter of the visible stars are selected, with at least 24 points between them and more space on larger displays. One star at a time brightens, gains a soft halo, and settles back to its usual brightness. The combined chance of adding X- or plus-shaped rays starts at 2%, rises by one percentage point after each halo-only twinkle, and caps at 8%. A shaped twinkle resets the chance to 2%. The shapes are equally likely unless the last two shaped twinkles matched, in which case the next shaped twinkle uses the opposite shape. Both variants use the star’s own color. A random pause of 50 ms to 3 seconds separates turns, and the order is reshuffled after each round.
- **Field crossfades.** Every 25 to 45 seconds, about 10% of the visible stars are replaced. The outgoing stars fade out over four seconds while the same number of new stars fade in at the same rate. The other stars keep their positions and brightness. Twinkling pauses during the transition and resumes with a spaced subset of the updated field.
- **Rare constellation reveals.** The reveal chance starts at 1% per crossfade. Each crossfade without a constellation adds 0.5 percentage points, up to 5%. A new reveal resets the chance to 1%. The figure is chosen uniformly from all 88 IAU constellations. Each figure spans a randomly selected 17–21% of the usable shorter screen edge and appears at a random spot with space for its label and clearing. Soft blue lines connect the stars in the catalog’s traditional figure, with the constellation name just below. Both fade in and out with the figure. Up to three background stars can stay near the edge of each clearing, with the figure and label kept clear. Twinkles stay outside the patch. Each visible constellation has a 5% chance to linger through the next crossfade. A new figure can appear in a separate patch, with at most three visible at once. The background returns when a figure leaves. A large figure can take more than the usual 10% of visible stars so its full shape fits.
- **Rare astronomical objects.** The reveal chance starts at 0.5% per crossfade. Each crossfade without an object adds 0.25 percentage points, up to 2.5%. A new reveal resets the chance to 0.5%. These odds are tracked independently of constellation reveals. The objects appear as small, unlabeled illustrations. Only constellations carry name labels. The catalog includes all eight planets and five recognized dwarf planets, plus spiral, elliptical, irregular, and merging galaxies and a gravitational lens. Deep-field objects are procedural illustrations inspired by Hubble observations. Each object has a 25% chance to linger through the next crossfade. [NASA planet and dwarf planet list](https://science.nasa.gov/solar-system/planets/) · [Hubble examples](https://science.nasa.gov/missions/hubble/hubble-observes-cosmic-contortions/)

Constellation figures use projected star positions from the BSD-licensed d3-celestial line data. The IAU defines the constellation regions, while the illustrated figures follow the source catalog. Both parts of Serpens are included as one constellation. [IAU constellation list](https://www.iau.org/IAU/Astronomy-FAQs/Constellations.aspx) · [Pinned source data](https://github.com/ofrohn/d3-celestial/blob/7e720a3de062059d4c5400a379146a601d9010e0/data/constellations.lines.json) · [License](Sources/ConstellationDataLicense.txt)

`Sources/AuroraStarfieldView.swift` contains the renderer and animation lifecycle. `Sources/Info.plist` identifies the principal class that macOS loads from the bundle.

## Pull requests

Branch from current `main`, push the topic branch, and open a focused PR using the template. Review the diff against the acceptance criteria, document the evidence and gaps, and integrate with a merge commit once checks pass or the owner accepts a documented exception. Roll back by opening a PR that reverts that merge commit, then rebuild and verify the applicable revision if an installed saver is affected.

See [AGENTS.md](AGENTS.md) for the standing project rules.

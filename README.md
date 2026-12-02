# Aurora Starfield

A native macOS screen saver inspired by the radial motion of early starfield screen savers. A procedural field uses a deep navy background, a multicolor star palette, and depth-dependent trails. All graphics are drawn at runtime.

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
2. Open System Settings and search for **Screen Saver**. Select **Aurora Starfield**. When macOS requests a preview-sized view, the preview rotates through Moving Field, Still Field, and Still Field Tour about every ten seconds. macOS Reduce Motion freezes the flight sample. Some macOS chooser versions request a full-screen-style render or display a static tile. In that case, the selected saver mode fills the preview or the chooser shows a still image. You can also look under **Wallpaper → Screen Saver…**.
3. Click **Done** to close the inline preview. Move the pointer or press a key to dismiss the full-screen saver during normal use. macOS controls when the saver starts automatically and whether a password is required afterward.

To update Aurora Starfield, select another screen saver, then open the new bundle in Finder. To uninstall, select another saver and move `AuroraStarfield.saver` from `~/Library/Screen Savers` to the Trash.

## How it works

- **Perspective** — Each star has a position and depth. As its depth decreases, its projected point moves outward from the center, grows, and brightens. Stars respawn at the far plane after passing the near plane.
- **Trails and color** — AppKit draws each star and a short line toward its deeper projected position. Both fields share a weighted palette. About 8.3% of ordinary stars are amber and 6.7% are soft green. Trails, halos, and twinkle rays use the star’s own color.
- **Animation** — The view requests a 60 Hz update interval and advances by elapsed time. It caps the elapsed step to limit jumps after a stall and uses fewer stars in the preview.

## Reduce Motion

Aurora Starfield uses the still starfield when **System Settings → Accessibility → Display → Reduce motion** is enabled. To use the still field with that macOS setting off, select Aurora Starfield in Screen Saver settings, open **Options…**, check **Always use Reduce Motion in Aurora Starfield**, and click **Done**. **Cancel** discards changes.

**Options…** stays available in Screen Saver settings whether the checkbox is on or off. When macOS Reduce Motion is on, the checkbox is disabled and the still field is always used. When macOS Reduce Motion, the override, and the tour are all off, the saver uses the outward-moving starfield and trails.

In **Options…**, check **Run Still Field Tour** and click **Done** to run the tour whenever the saver is active. Turning the tour off restores the regular motion preference and, if the saver is still, the standard reveal rates.

## Mode timing and reveal rates

| Event | Moving Field | Still Field | Still Field Tour |
| --- | --- | --- | --- |
| Field motion | Continuous outward flight with trails | Fixed star positions | Fixed star positions |
| Crossfade | — | Every 25–45 seconds | Every 25–45 seconds |
| Stars replaced | Respawn individually at the far plane | About 10% of visible stars over four seconds | About 10% of visible stars over four seconds |
| Constellation reveals | — | Starts at 1% per crossfade, rises by 0.5 percentage points per miss, caps at 5% | Independent 10–15 second timer, with one constellation followed by two astronomical objects in a shuffled rotation |
| Astronomical object reveals | — | Starts at 0.5% per crossfade, rises by 0.25 percentage points per miss, caps at 2.5% | Two objects per three-exhibit rotation, on the same independent timer |
| Lingering | — | 5% for each visible constellation and 25% for each visible astronomical object per crossfade | Up to three exhibits linger. The oldest fades out before the next fades in. |
| Twinkles | — | One eligible star at a time between crossfades | Same twinkle rules as Still Field |

Both still modes use the same ordinary-star generation and crossfade timing. The tour schedules exhibit reveals separately from ordinary-star crossfades. In the tour, nearby background stars dim as an exhibit appears and regain their brightness as it fades away. If the two animations would overlap, the pending animation waits for the current one. Both chooser samples start their first crossfade after about a second so it fits in the preview. In Still Field, feature reveals are attempted only during ordinary-star crossfades. Constellation and astronomical object odds are tracked independently. A new reveal resets that feature’s chance to its starting value. A feature that lingers does not count as a new reveal. Large constellations can use more than the usual 10% of visible stars, and at most three features can share the screen.

### Twinkle timing in both still modes

- Up to a quarter of eligible visible stars take turns, spaced at least 24 points apart with more space on larger displays. Crimson stars pulse independently in both still modes. Each keeps its own halo and pulse period of 2.8–6.5 seconds. Round halos account for 50%, X halos for 25%, and + halos for 25%. Crimson stars stay out of the regular twinkle rotation.
- Each pulse lasts 0.9–1.35 seconds. A random pause of 50 ms to 3 seconds follows before another star can start. Twinkles pause during crossfades and stay outside the cleared patches around figures.
- The combined chance of X- or +-shaped rays starts at 2%, rises by one percentage point after each halo-only twinkle, and caps at 8%. A shaped twinkle resets the chance to 2%. X and + are equally likely unless the last two shaped twinkles matched. The next shaped twinkle then uses the opposite shape. All rays match the star’s color.

### Star colors and sky features

| Star color | Moving Field | Still Field and Still Field Tour |
| --- | --- | --- |
| Pale blue | 61.7% | 61.7% of non-crimson ordinary stars |
| Blue | 23.3% | 23.3% of non-crimson ordinary stars |
| Amber | 8.3% | 8.3% of non-crimson ordinary stars |
| Soft green | 6.7% | 6.7% of non-crimson ordinary stars |
| Crimson | — | 0.5% base chance per ordinary star, up to 10% |
| Royal purple | 2.5% per separate half-second roll | 2.5% per separate half-second roll |

Soft green stars have brighter, slightly larger cores. Both still modes share their ordinary star generation. Each completed crossfade that generates no crimson stars raises the chance by 0.5 percentage points, up to 10%. Generating a crimson star resets the chance to 0.5% immediately, including for the remaining stars in that crossfade. Trails, halos, and rays follow the star’s color.

Purple stars use a separate generator in all three modes. It rolls every half second with a 2.5% chance per roll. In Moving Field, an invisible radius sweeps counterclockwise and places royal-purple stars along its length. After a successful Moving Field roll, 85% of events produce one star and 15% produce a cluster of two to ten. Smaller clusters are more common. From there they move straight outward with the same trails as the other moving stars. In both still modes, a purple star stays in place for 7.5–35 seconds and may twinkle, pulse, or shine steadily. Each keeps a round, X, or + halo for its lifetime. Its behavior and halo each differ from those of the previous purple star. Purple stars have brighter cores and stronger violet glows in all modes, with brighter trails in Moving Field.

Both still modes also generate unlabeled diffuse nebulae, gas clouds, and distant galaxies. The first placement is attempted after 8–16 seconds, then every 12–24 seconds when space permits. Up to three can be visible for 60–120 seconds each, including slow fades. Diffuse objects have their own timer, occupy a separate layer behind the stars, and reserve clear space around featured exhibits. Diffuse objects fade on their own lifetimes. Their arrival and departure do not retire constellations or featured astronomical objects, and feature reveals leave existing diffuse objects in place.

Constellations span about 17–21% of the usable shorter screen edge and appear in randomly placed clearings. Soft blue lines join the stars, and a label names the figure. Up to three background stars can remain around each clearing’s edge.

The unlabeled astronomical objects include all eight planets and five recognized dwarf planets, plus spiral, elliptical, irregular, and merging galaxies and a gravitational lens. Deep-field objects are procedural illustrations inspired by Hubble observations. [NASA planet and dwarf planet list](https://science.nasa.gov/solar-system/planets/) · [Hubble examples](https://science.nasa.gov/missions/hubble/hubble-observes-cosmic-contortions/)

Constellation figures use projected star positions from the BSD-licensed d3-celestial line data. The IAU defines the constellation regions, while the illustrated figures follow the source catalog. Both parts of Serpens are included as one constellation. [IAU constellation list](https://www.iau.org/IAU/Astronomy-FAQs/Constellations.aspx) · [Pinned source data](https://github.com/ofrohn/d3-celestial/blob/7e720a3de062059d4c5400a379146a601d9010e0/data/constellations.lines.json) · [License](Sources/ConstellationDataLicense.txt)

`Sources/AuroraStarfieldView.swift` contains the renderer and animation lifecycle. `Sources/Info.plist` identifies the principal class that macOS loads from the bundle.

## Pull requests

Branch from current `main`, push the topic branch, and open a focused PR using the template. Review the diff against the acceptance criteria, document the evidence and gaps, and integrate with a merge commit once checks pass or the owner accepts a documented exception. Roll back by opening a PR that reverts that merge commit, then rebuild and verify the applicable revision if an installed saver is affected.

See [AGENTS.md](AGENTS.md) for the standing project rules.

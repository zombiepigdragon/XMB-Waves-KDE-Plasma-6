# XMB Waves — KDE Plasma 6 wallpaper

[![CI](https://github.com/zombiepigdragon/XMB-Waves-KDE-Plasma-6/actions/workflows/ci.yml/badge.svg)](https://github.com/zombiepigdragon/XMB-Waves-KDE-Plasma-6/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/zombiepigdragon/XMB-Waves-KDE-Plasma-6?sort=semver)](https://github.com/zombiepigdragon/XMB-Waves-KDE-Plasma-6/releases/latest)

An animated desktop wallpaper for KDE Plasma 6 in the style of the PlayStation 3
"XMB" (XrossMediaBar) home screen: a soft, glowing ribbon of waves drifting
across a coloured gradient, with faint sparkles around it.

Like the original console, the background colour follows the **month** and gets
darker at **night**. This plugin adds **weather** on top: clouds, fog, rain,
storms and snow each change the colours and how the waves move.

![All twelve monthly themes, day and night](docs/months.jpg)

The rendering is a port of the reverse-engineering work in
[linkev/PlayStation-3-XMB](https://github.com/linkev/PlayStation-3-XMB) (a WebGL
recreation), moved entirely onto the GPU and wired into Plasma.

- [Features](#features)
- [How the look changes](#how-the-look-changes): month, time of day, weather
- [Requirements](#requirements)
- [Building](#building)
- [Installing](#installing), from a release download or your own build
- [Settings](#settings)
- [Performance](#performance)
- [Development](#development)
- [Troubleshooting](#troubleshooting)
- [Credits and licence](#credits-and-licence)

## Features

- Faithful XMB wave ribbon and sparkles, rendered with GPU shaders.
- All twelve PS3 monthly colour themes, each with day and night variants.
- Smooth day ↔ night transitions that follow Plasma's own day/night schedule
  (the one Night Light and day/night wallpapers use). Alternatives: a
  latitude/longitude, fixed times, or always day / always night.
- Calmer, slower waves at night (configurable).
- Live weather from KDE's built-in weather service. It uses the same providers
  as Plasma's weather widget (BBC, DWD, Environment Canada, NOAA, wetter.com),
  so there's no API key or extra account. A manual weather setting is also
  available.
- Other colour sources: a fixed month, your Plasma accent colour, or any colour.
- Full Plasma integration: settings live in *Desktop and Wallpaper*. The
  wallpaper can supply Plasma's *Accent colour from wallpaper*. Right-click the
  desktop to pause or resume. It also works as a lock screen wallpaper.
- Low resource use. It pauses when covered by maximized or full-screen windows,
  limits the frame rate, and saves power on battery. See
  [Performance](#performance).

## How the look changes

Three things decide what you see at any moment: the **month** picks the colour
theme, the **time of day** moves it between its day and night variants, and the
**weather** (if enabled) adjusts colour and motion on top of that. Changes blend
in gradually over a few seconds; nothing ever snaps.

### Month (season)

On a real PS3 with the default "Original" theme, the background colour changes
on the first of every month. This wallpaper does the same in its default
**Monthly** colour scheme. The colours are the PS3's own, measured from the
console's background textures by the reference project:

| Month | Day | Night |
|---|---|---|
| January | Silver grey | Grey fading to black |
| February | Gold / yellow | Pale khaki fading to black |
| March | Lime green | Sage green fading to black |
| April | Pink (blush to rose) | Dusty pink fading to black |
| May | Deep green | Dark green fading to near-black |
| June | Purple / lavender | Lilac fading to black |
| July | Teal / cyan | Dark teal fading to black |
| August | Blue (navy to sky blue) | Cyan fading to navy |
| September | Magenta / violet | Purple fading to black |
| October | Orange / amber | Amber fading to black |
| November | Bronze / brown | Bronze fading to black |
| December | Red | Dark red fading to black |

The picture at the top of this page shows every one of these.

To keep one colour all year, choose **Fixed month**, **System accent color**
(follows your Plasma accent colour) or **Custom color** under *Colors*. For a
single colour the wallpaper builds a matching day and night pair itself.

### Time of day

The wallpaper tracks a "day amount" between full night and full day, and
blends the month's day and night gradients by it:

- **Night:** the darker night gradient (usually fading to black). Waves move
  more slowly (60% of daytime speed by default, adjustable as *Night speed*),
  and sparkles are slightly brighter.
- **Sunrise and sunset:** a gradual blend between the two, about an hour long.
  A gentle warm tint peaks halfway through (*Twilight warmth*, 0 turns it off).
- **Day:** the bright day gradient at normal speed.

Where sunrise and sunset come from (*Day and night* setting):

1. **Follow system** (default) uses Plasma's day/night schedule from System
   Settings. That schedule comes from your Night Light location (automatic or
   manual) or your configured times, available in Plasma 6.5 and later. If
   it's unavailable, the weather station's location is used when weather is
   enabled, otherwise the fallback sunrise and sunset times.
2. **Sun position at a location** calculates the real sun height for a
   latitude and longitude you enter. Dawn starts when the sun is 6° below the
   horizon and full day begins at 6° above.
3. **Fixed sunrise and sunset times** at clock times you choose.
4. **Always day** / **Always night**.

### Weather

Weather is **off** by default. Under *Weather* you can choose **Live** (search
for your town; the wallpaper then checks conditions every 30 minutes) or
**Manual** (pick a condition yourself). The **Influence** slider scales every
effect, from 0% (no effect) to 100%.

![The August theme under each weather condition](docs/weather.jpg)

| Condition | Colours | Waves | Sparkles |
|---|---|---|---|
| Clear | Unchanged | Unchanged | Unchanged |
| Partly cloudy | Slightly less saturated | Unchanged | Slightly fewer |
| Cloudy | Greyer and a little darker | Slightly slower and lower | Fewer |
| Fog / mist | Washed out and grey | Slower, smoother and fainter | Half as many |
| Rain | Greyer and darker | Faster, taller and choppier | Fewer |
| Storm | Much darker and greyer | Much faster, taller and very choppy | Few |
| Snow (incl. sleet and hail) | Paler and brighter | Slower and gentler | Many more |

Weather combines with the time of day. A stormy night is the night gradient,
darkened and desaturated further, with fast, choppy waves.

## Requirements

You can build on one machine and install on another (see
[Installing](#installing)). Each side needs different things.

### Build machine

| Tool | Why | Package names (typical) |
|---|---|---|
| [`just`](https://github.com/casey/just) | Runs the build recipes | `just` |
| `qsb` (Qt 6 Shader Tools) | Compiles the GPU shaders | Fedora: `qt6-qtshadertools` · Arch: `qt6-shadertools` · Debian/Ubuntu: `qt6-shader-baker` · openSUSE: `qt6-shadertools` |
| `zip` | Creates the installable archive | `zip` |
| `node` *(optional)* | Runs `just test` | `nodejs` |
| `qml` *(optional)* | Runs `just preview` | Fedora: `qt6-qtdeclarative` · Arch: `qt6-declarative` · Debian/Ubuntu: `qml-qt6` |

`qsb` often isn't on `PATH` (distros put it in Qt's private `bin` or `libexec`
directory). The Justfile looks in the usual places and asks `qtpaths6`. If it
still can't find it, point at it directly:

```sh
QSB=/usr/lib64/qt6/bin/qsb just package
```

The build machine doesn't need Plasma, and its Qt version doesn't have to match
the target's: the compiled shaders work with any Qt 6 release.

### Target machine (where the wallpaper runs)

- KDE Plasma 6.0 or newer, with `kpackagetool6` (it comes with Plasma).
- Optional pieces, all part of a normal Plasma install:
  - **Plasma 6.5+** (KNightTime) to follow the system day/night schedule.
    Older releases use the fallback times or a location.
  - **plasma5support** (KDE's weather and power data engines) for live weather
    and battery detection.
  - **Plasma's task manager library** (always present on a Plasma desktop) to
    pause while windows cover the desktop.

If an optional piece is missing, that feature quietly falls back; the
wallpaper itself keeps working.

## Building

```sh
git clone <this repository> xmb-waves
cd xmb-waves
just package
```

This compiles the shaders and writes the installable archive to
`dist/plasma.wallpaper.xmbwaves-<version>.zip`. Other recipes:

| Recipe | What it does |
|---|---|
| `just build` | Assemble the package in `build/package/` (no archive) |
| `just package` | `build`, then create the archive in `dist/` |
| `just install` | `package`, then install it for the current user |
| `just install-file <zip>` | Install or upgrade a pre-built archive |
| `just uninstall` | Remove the wallpaper for the current user |
| `just reload` | Restart plasmashell (picks up an upgraded version) |
| `just preview` | Open the scene in a standalone window, no Plasma needed |
| `just test` | Unit and package consistency tests, plus advisory QML lint |
| `just screenshot [file]` | Render one frame to an image (used by CI; needs a display or `xvfb-run`) |
| `just clean` | Delete `build/` and `dist/` |

Run `just` on its own to list them.

## Installing

### From a release (no build tools needed)

1. Download `plasma.wallpaper.xmbwaves-<version>.zip` from the
   [latest release](https://github.com/zombiepigdragon/XMB-Waves-KDE-Plasma-6/releases/latest).
2. Optionally verify it: `sha256sum -c SHA256SUMS` (also attached to the
   release), or `gh attestation verify <zip> --repo zombiepigdragon/XMB-Waves-KDE-Plasma-6`. The
   attestation proves it was built by this repository's GitHub workflow.
3. Install it as described in step 3 of
   [On a different machine](#on-a-different-machine) below.

### On the same machine

```sh
just install
```

### On a different machine

1. On the build machine: `just package`.
2. Copy `dist/plasma.wallpaper.xmbwaves-<version>.zip` to the target machine.
3. On the target machine, as the user who will use it (no build tools needed):

   ```sh
   kpackagetool6 --type Plasma/Wallpaper --install plasma.wallpaper.xmbwaves-<version>.zip
   ```

   To upgrade an existing install, use `--upgrade` instead of `--install`.
   If the target has `just` and a copy of this repository,
   `just install-file /path/to/the.zip` does whichever of the two is needed.

   Without `kpackagetool6`, extract the archive by hand:

   ```sh
   mkdir -p ~/.local/share/plasma/wallpapers/plasma.wallpaper.xmbwaves
   unzip plasma.wallpaper.xmbwaves-<version>.zip -d ~/.local/share/plasma/wallpapers/plasma.wallpaper.xmbwaves
   ```

   For all users, run `kpackagetool6` as root with `--global`; it installs under
   `/usr/share/plasma/wallpapers/`.

### Turning it on

1. Right-click the desktop → **Desktop and Wallpaper…** (or System Settings →
   *Wallpaper*).
2. Set **Wallpaper type** to **XMB Waves**. The settings appear below it.
3. Click **Apply**.

For the lock screen: System Settings → **Screen Locking** → **Configure
Appearance…** → set the wallpaper type to **XMB Waves**.

After upgrading a wallpaper that's already in use, run `just reload` (or log out
and back in) so plasmashell loads the new version.

### Uninstalling

```sh
kpackagetool6 --type Plasma/Wallpaper --remove plasma.wallpaper.xmbwaves
```

## Settings

Everything is in the wallpaper settings page (see
[Turning it on](#turning-it-on)).

| Section | Setting | Default | Notes |
|---|---|---|---|
| Colors | Color scheme | Monthly | Monthly / Fixed month / System accent color / Custom color |
| Time of Day | Day and night | Follow system | See [Time of day](#time-of-day) |
| | Fallback sunrise / sunset | 06:30 / 18:30 | Used by *Fixed times*, and by *Follow system* when no schedule is available |
| | Night speed | 60% | Wave speed at night relative to daytime |
| | Twilight warmth | 30% | Warm tint during sunrise and sunset |
| Weather | Weather effects | Off | Off / Live (KDE weather service) / Manual |
| | Location | none | Search by town; results come from all of KDE's weather providers |
| | Influence | 100% | Scales every weather effect |
| Animation | Speed, wave height, wave opacity | 100%, 100%, 70% | |
| | Sparkles, sparkle density | on, 75% | |
| Performance | Frame rate limit | 30 fps | 15 / 24 / 30 / 60 / display refresh rate |
| | Pause animation | While a maximized or full-screen window covers it | Or: never / while any window is open on that screen |
| | On battery | Limit to 15 fps | Or: no change / pause |
| | Pause when animations are disabled system-wide | on | Respects *Animation speed: Instant* (reduced motion) |
| | Wave detail | Normal | Low / Normal / High mesh resolution |
| | Smooth wave edges | off | 4× multisampling; uses extra video memory |
| | Provide accent colour | on | Supplies *Accent colour from wallpaper*; changes at most twice a day |

The desktop right-click menu also has **Pause Wave Animation** /
**Resume Wave Animation**. It lasts until plasmashell restarts.

## Performance

The wallpaper is designed to cost nothing when you can't see it, and very
little when you can:

- **All drawing happens on the GPU.** The reference project computes the wave
  shape on the CPU every frame. Here those calculations run in the vertex
  shader, and the sparkles are generated procedurally in a fragment shader. Per
  frame, the CPU only advances one number.
- **Capped frame rate.** The default is 30 fps; on battery it drops to 15 fps
  (or pauses, if you choose).
- **Real pauses.** While paused, nothing in the scene changes, so Qt Quick
  stops drawing it altogether. Measured: 60 frames per 2 s while animating at
  30 fps, 1 frame (the final still) per 2 s while paused. The wallpaper pauses
  when:
  - a maximized or full-screen window covers that screen,
  - the wallpaper or its window is hidden,
  - you pause it from the context menu,
  - global animations are disabled, or
  - on battery, if you chose that.
- **Nothing extra while idle.** Colour, time-of-day and weather values update
  once a minute. Window tracking, battery state, weather and the day/night
  schedule are each loaded only if a setting needs them, and all of them are
  event-driven, not polled. The weather service is contacted only when live
  weather is on, and at most every 30 minutes.
- **Small memory footprint.** There are no textures or offscreen buffers (unless
  *Smooth wave edges* is on), just three small shader programs and one mesh.
- **Long uptimes stay smooth.** All motion repeats exactly every 2 hours of
  animation time, and the clock wraps around, so floating-point precision never
  degrades however long the desktop runs.
- **No theme thrashing.** The accent colour offered to Plasma changes only
  between day and night (and with the month). Accent changes make every
  application repaint.

## Development

```
package/                  The Plasma package (copied into build/package/)
  metadata.json           Plugin metadata (id: plasma.wallpaper.xmbwaves)
  contents/config/main.xml  Settings schema (KConfigXT)
  contents/ui/main.qml      Wallpaper entry point: settings, time, weather, pausing
  contents/ui/XmbScene.qml  The renderer (plain QtQuick; reused by the preview)
  contents/ui/Sky.js        Pure logic: presets, sun position, schedules, weather
  contents/ui/config.qml    Settings page
  contents/ui/*Source.qml, OcclusionWatcher.qml, WeatherLocationSearch.qml
                            Optional integrations, each loaded on demand
shaders/                  GLSL sources; `just build` compiles them to .qsb
dev/preview.qml           Standalone preview window
tests/                    Unit tests (Sky.js) and package consistency tests (node)
.github/                  CI, release workflows and Dependabot configuration
docs/                     Images used by this README
```

`just preview` opens the scene in a window without Plasma. Use the arrow keys
to change month (left/right) and time of day (up/down), **W** to cycle the
weather, **Space** to pause and **Q** to quit. Options such as
`just preview --month 12 --day 0 --weather 5` set the starting state, and
`--screenshot out.png` saves a single frame.

To try a changed build on the desktop: `just install && just reload`.

### Continuous integration and releases

GitHub Actions (`.github/workflows/`) runs on every push and pull request:

- **Tests:** `tests/sky.test.js` and `tests/package.test.js` (settings schema,
  settings page, `main.qml` and shaders agree with each other).
- **Lint:** actionlint for the workflows; `metadata.json` and `main.xml`
  validity; advisory `qmllint`.
- **Build:** `just package` on Ubuntu 24.04, an archive contents check, and a
  render smoke test that draws a frame with the compiled shaders on software
  OpenGL. The archive and rendered frame are uploaded as workflow artifacts.

The release archive is built with Ubuntu 24.04's Qt 6.4 on purpose: shaders
compiled by an older Qt load in every newer Qt, so one archive works on every
Plasma 6 release.

To publish a release:

1. Bump `"Version"` in `package/metadata.json` and commit.
2. Tag the commit with the same version and push the tag:

   ```sh
   git tag -a v1.2.3 -m "XMB Waves 1.2.3"
   git push origin v1.2.3
   ```

   A tag with a suffix (e.g. `v1.2.3-rc.1`) makes a pre-release.

The release workflow reruns all checks and refuses tags that don't match the
package version. It then publishes the archive with a `SHA256SUMS` file and a
signed build-provenance attestation. Archives are reproducible: building the
same commit again gives a byte-identical zip.

## Troubleshooting

- **The wallpaper is black, or it's missing from the list.** Install the
  archive from `dist/` (or use `just install`), not the `package/` folder: the
  shaders only exist after a build. Then run `just reload`.
- **Day and night never change with *Follow system*.** Your Plasma may be older
  than 6.5. Switch to *Sun position at a location* or *Fixed sunrise and
  sunset times*.
- **The weather location search finds nothing.** Check that `plasma5support`
  is installed. Then try a larger nearby town; each provider only covers some
  regions.
- **Logs:** `journalctl --user -b | grep -i xmb`, or run `plasmashell --replace`
  in a terminal to watch its output.

## Credits and licence

- Wave model, colour presets and sparkle parameters are derived from
  [linkev/PlayStation-3-XMB](https://github.com/linkev/PlayStation-3-XMB)
  (MIT), which itself builds on a CodePen by Alphardex.
- The XMB design belongs to Sony Interactive Entertainment. This is an
  unofficial tribute with no affiliation.

Released under the MIT License; see [LICENSE](LICENSE).

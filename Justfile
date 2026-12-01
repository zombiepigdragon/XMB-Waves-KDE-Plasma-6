# XMB Waves - KDE Plasma 6 wallpaper plugin.
#
# Build requirements: just, Qt 6 Shader Tools (`qsb`), zip.
# Install requirements: KDE Plasma 6 (`kpackagetool6`).
# Optional: node (tests), Qt 6 `qml` (preview/screenshot), qmllint (lint).
# Run `just --list` for all recipes.

set shell := ["bash", "-euo", "pipefail", "-c"]

plugin_id := "plasma.wallpaper.xmbwaves"
version := `sed -n 's/.*"Version": *"\([^"]*\)".*/\1/p' package/metadata.json`
build_dir := "build"
pkg_dir := build_dir / "package"
dist_dir := "dist"
artifact := dist_dir / plugin_id + "-" + version + ".zip"

# qsb is not always on PATH (distros install it under Qt's libexec/bin dir).
# Override with `QSB=/path/to/qsb just build`.
qsb := env_var_or_default("QSB", `
    for c in qsb qsb-qt6 qsb6; do command -v "$c" >/dev/null 2>&1 && { command -v "$c"; exit 0; }; done
    for q in qtpaths6 qtpaths qmake6; do
        if command -v "$q" >/dev/null 2>&1; then
            for key in QT_HOST_BINS QT_HOST_LIBEXECS QT_INSTALL_BINS QT_INSTALL_LIBEXECS; do
                d=$("$q" --query "$key" 2>/dev/null || true)
                [ -n "$d" ] && [ -x "$d/qsb" ] && { echo "$d/qsb"; exit 0; }
            done
        fi
    done
    for d in /usr/lib/qt6/bin /usr/lib64/qt6/bin /usr/lib/qt6/libexec /usr/lib64/qt6/libexec /usr/lib/x86_64-linux-gnu/qt6/bin /usr/lib/aarch64-linux-gnu/qt6/bin; do
        [ -x "$d/qsb" ] && { echo "$d/qsb"; exit 0; }
    done
    echo qsb
`)

# Qt's `qml` runtime, used by preview/screenshot. Override with QML=/path/to/qml.
qml := env_var_or_default("QML", `
    for c in qml qml6 qml-qt6; do command -v "$c" >/dev/null 2>&1 && { command -v "$c"; exit 0; }; done
    for d in /usr/lib/qt6/bin /usr/lib64/qt6/bin /usr/lib/x86_64-linux-gnu/qt6/bin /usr/lib/aarch64-linux-gnu/qt6/bin; do
        [ -x "$d/qml" ] && { echo "$d/qml"; exit 0; }
    done
    echo qml
`)

# Timestamp for archive entries, so identical sources give an identical zip.
# Defaults to the last commit time; override with SOURCE_DATE_EPOCH.
source_date_epoch := env_var_or_default("SOURCE_DATE_EPOCH", `git log -1 --format=%ct 2>/dev/null || echo 315532800`)

# List recipes.
default:
    @just --list --unsorted

# Assemble the plugin package (QML + compiled shaders) in build/package.
build:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! command -v "{{ qsb }}" >/dev/null 2>&1 && [ ! -x "{{ qsb }}" ]; then
        echo "error: qsb (Qt 6 Shader Tools) not found. Install it (see README) or set QSB=/path/to/qsb." >&2
        exit 1
    fi
    rm -rf "{{ pkg_dir }}"
    mkdir -p "{{ pkg_dir }}/contents/shaders"
    cp -r package/. "{{ pkg_dir }}/"
    for src in shaders/*.vert shaders/*.frag; do
        out="{{ pkg_dir }}/contents/shaders/$(basename "$src").qsb"
        # GLSL ES 100 / GLSL 120 / 150, HLSL 5.0, MSL 1.2 and SPIR-V: every Qt RHI
        # backend Plasma can run on. (Same set as `--qt6`, spelled out because
        # older qsb releases lack that shorthand.) Shader packs from an older
        # Qt load in newer Qt, so building with the oldest Qt 6 is the most
        # compatible choice.
        "{{ qsb }}" --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$out" "$src"
    done
    echo "Built {{ pkg_dir }} (version {{ version }})"

# Build the installable archive in dist/ (reproducible: fixed timestamps and file order).
package: build
    mkdir -p "{{ dist_dir }}"
    rm -f "{{ artifact }}"
    find "{{ pkg_dir }}" -exec touch -h -d "@{{ source_date_epoch }}" {} +
    cd "{{ pkg_dir }}" && find . -mindepth 1 | sed 's|^\./||' | LC_ALL=C sort | TZ=UTC zip -q -X -D -@ "{{ justfile_directory() }}/{{ artifact }}"
    @echo "Created {{ artifact }}"

# Install (or upgrade) the plugin for the current user from a fresh build.
install: package
    just install-file "{{ artifact }}"

# Install (or upgrade) a pre-built archive for the current user.
install-file archive:
    #!/usr/bin/env bash
    set -euo pipefail
    command -v kpackagetool6 >/dev/null || { echo "error: kpackagetool6 not found (is this a Plasma 6 system?)" >&2; exit 1; }
    if kpackagetool6 --type Plasma/Wallpaper --show "{{ plugin_id }}" >/dev/null 2>&1; then
        kpackagetool6 --type Plasma/Wallpaper --upgrade "{{ archive }}"
    else
        kpackagetool6 --type Plasma/Wallpaper --install "{{ archive }}"
    fi
    echo "Installed. Select 'XMB Waves' in Desktop and Wallpaper settings."
    echo "If an older version was already active, run 'just reload' to restart plasmashell."

# Remove the plugin for the current user.
uninstall:
    kpackagetool6 --type Plasma/Wallpaper --remove "{{ plugin_id }}"

# Restart plasmashell so an upgraded plugin is reloaded.
reload:
    systemctl --user restart plasma-plasmashell.service

# Preview the scene in a standalone window (needs Qt 6 `qml`; no Plasma required).
preview *args: build
    "{{ qml }}" dev/preview.qml -- --package "{{ pkg_dir }}" {{ args }}

# Render one frame of the scene to an image (needs a display; use xvfb-run when headless).
screenshot file="build/screenshot.png" *args="--month 8 --time 40": build
    "{{ qml }}" dev/preview.qml -- --package "{{ pkg_dir }}" --size 1280x720 {{ args }} --screenshot "{{ file }}"
    @test -s "{{ file }}" || { echo "error: no screenshot was written" >&2; exit 1; }

# Run unit and package consistency tests (needs node), then the advisory QML lint if qmllint is available.
test:
    node tests/sky.test.js
    node tests/package.test.js
    @if command -v qmllint >/dev/null 2>&1; then just lint; else echo "qmllint not found; skipping QML lint"; fi

# Advisory QML lint (never fails: Plasma imports often don't resolve outside Plasma dev setups).
lint:
    -qmllint package/contents/ui/*.qml dev/preview.qml

# Remove build outputs.
clean:
    rm -rf "{{ build_dir }}" "{{ dist_dir }}"

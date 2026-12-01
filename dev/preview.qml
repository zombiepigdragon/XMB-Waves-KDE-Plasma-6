// SPDX-License-Identifier: MIT
//
// Standalone preview of the XMB scene without Plasma.
//
//   just preview                       interactive window
//   just preview --screenshot out.png  render one frame and exit
//
// Options (after `--`):
//   --package DIR      built package directory (default: build/package)
//   --time SECONDS     initial animation time
//   --month 1..12      month preset (default: current month)
//   --day 0..1         day factor (default: 1)
//   --weather N        0 clear, 1 partly cloudy, 2 cloudy, 3 fog, 4 rain, 5 storm, 6 snow
//   --size WxH         window size (default 1280x720)
//   --screenshot FILE  save a frame to FILE and quit
//
// Keys: Left/Right month, Up/Down day factor, W weather, Space pause, Q quit.

import QtQuick
import QtQuick.Window

Window {
    id: win

    readonly property var args: parseArgs(Qt.application.arguments)
    readonly property string packageDir: args["package"] || "build/package"
    readonly property string uiDir: Qt.resolvedUrl("../" + packageDir + "/contents/ui/")

    property int month: args.month ? parseInt(args.month) - 1 : new Date().getMonth()
    property real dayFactor: args.day !== undefined ? parseFloat(args.day) : 1
    property int weather: args.weather !== undefined ? parseInt(args.weather) : 0
    property bool paused: false
    property real animTime: args.time ? parseFloat(args.time) : 0

    readonly property var weatherNames: ["clear", "partly cloudy", "cloudy", "fog", "rain", "storm", "snow"]

    width: args.size ? parseInt(args.size.split("x")[0]) : 1280
    height: args.size ? parseInt(args.size.split("x")[1]) : 720
    visible: true
    color: "black"
    title: "XMB Waves preview - month " + (month + 1) + ", day " + dayFactor.toFixed(2) + ", " + weatherNames[weather]

    function parseArgs(argv) {
        const out = {};
        for (let i = 0; i < argv.length; ++i) {
            if (argv[i].startsWith("--") && argv[i] !== "--") {
                const key = argv[i].substring(2);
                const next = argv[i + 1];
                out[key] = (next !== undefined && !next.startsWith("--")) ? argv[++i] : "1";
            }
        }
        return out;
    }

    Loader {
        id: skyLoader
        // Sky.js lives in the package; load it through a tiny inline component
        // so the preview always uses the packaged logic.
        source: win.uiDir + "XmbScene.qml"
        anchors.fill: parent
        focus: true

        onLoaded: win.apply()

        Keys.onPressed: event => {
            switch (event.key) {
            case Qt.Key_Left: win.month = (win.month + 11) % 12; break;
            case Qt.Key_Right: win.month = (win.month + 1) % 12; break;
            case Qt.Key_Up: win.dayFactor = Math.min(1, win.dayFactor + 0.1); break;
            case Qt.Key_Down: win.dayFactor = Math.max(0, win.dayFactor - 0.1); break;
            case Qt.Key_W: win.weather = (win.weather + 1) % 7; break;
            case Qt.Key_Space: win.paused = !win.paused; break;
            case Qt.Key_Q: Qt.quit(); break;
            default: return;
            }
            win.apply();
        }
    }

    // Reuse the wallpaper's composition logic exactly.
    property var sky: null
    Component.onCompleted: {
        const c = Qt.createQmlObject('import QtQuick; import "' + uiDir + 'Sky.js" as Sky; QtObject { function get() { return Sky; } }', win);
        sky = c.get();
        apply();
    }

    function apply() {
        if (!sky || !skyLoader.item)
            return;
        const p = sky.palette(sky.ColorMode.Monthly, month, 1, [0, 0, 0]);
        const s = sky.compose({
            palette: p,
            dayFactor: dayFactor,
            weather: sky.weatherModifiers(weather, 1),
            speed: 1, nightSpeed: 0.6, amplitude: 1, waveAlpha: 0.7, sparkles: 0.75, warmth: 0.3
        });
        const scene = skyLoader.item;
        scene.colorStart = Qt.rgba(s.start[0], s.start[1], s.start[2], 1);
        scene.colorEnd = Qt.rgba(s.end[0], s.end[1], s.end[2], 1);
        scene.angle = s.angle;
        scene.amplitude = s.amplitude;
        scene.turbulence = s.turbulence;
        scene.waveAlpha = s.waveAlpha;
        scene.sparkleAlpha = s.sparkleAlpha;
        scene.sparkleDensity = s.sparkleDensity;
        scene.time = animTime;
        speed = s.speed;
    }

    property real speed: 1
    property double lastMs: Date.now()

    FrameAnimation {
        running: !win.paused && !win.args.screenshot && skyLoader.item !== null
        onTriggered: {
            const now = Date.now();
            const dt = Math.min(0.25, (now - win.lastMs) / 1000);
            win.lastMs = now;
            win.animTime = (win.animTime + dt * win.speed) % 7200;
            skyLoader.item.time = win.animTime;
        }
    }

    Timer {
        running: !!win.args.screenshot && skyLoader.item !== null
        interval: 500
        onTriggered: {
            skyLoader.item.grabToImage(result => {
                const ok = result.saveToFile(win.args.screenshot);
                console.log(ok ? "saved " + win.args.screenshot : "failed to save " + win.args.screenshot);
                Qt.quit();
            });
        }
    }
}

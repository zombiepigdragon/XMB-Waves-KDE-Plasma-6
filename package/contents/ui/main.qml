// SPDX-License-Identifier: MIT
//
// XMB Waves wallpaper entry point.
//
// Performance model:
//  * Rendering is entirely on the GPU (see XmbScene.qml and shaders/). The
//    only per-frame CPU work is advancing one number.
//  * The frame rate is capped (30 fps by default) and drops further on
//    battery.
//  * Animation stops completely, leaving a static frame and zero per-frame
//    work, when the wallpaper is hidden, covered by maximized/full screen
//    windows, paused from the desktop context menu, on battery (optional) or
//    when global animations are disabled.
//  * Time of day / weather are re-evaluated once a minute; the weather
//    engine, KNightTime, battery and window tracking are only instantiated
//    when the corresponding option needs them.

import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

import "Sky.js" as Sky

WallpaperItem {
    id: root

    readonly property string domain: "plasma_wallpaper_plasma.wallpaper.xmbwaves"
    readonly property var cfg: configuration

    // The lock screen (kscreenlocker_greet) hosts wallpapers too; desktop
    // windows are irrelevant there.
    readonly property bool inLockScreen: Qt.application.name.indexOf("kscreenlocker") !== -1

    // ------------------------------------------------------------------
    // Pausing

    property bool userPaused: false

    readonly property bool windowShown: Window.window ? (Window.window.visible && Window.window.visibility !== Window.Hidden && Window.window.visibility !== Window.Minimized) : true
    readonly property bool covered: occlusion.item ? occlusion.item.covered : false
    readonly property bool onBattery: power.item ? power.item.onBattery : false
    readonly property bool reducedMotion: cfg.RespectAnimationSpeed && Kirigami.Units.longDuration <= 1
    readonly property bool animating: !userPaused && visible && width > 0 && height > 0 && windowShown
        && !covered && !(onBattery && cfg.BatteryMode === 2) && !reducedMotion

    // 0 means "follow the display refresh rate".
    readonly property int frameRate: {
        const fps = Math.max(0, cfg.FrameRate | 0);
        if (onBattery && cfg.BatteryMode === 1)
            return fps === 0 ? 15 : Math.min(fps, 15);
        return fps;
    }

    // ------------------------------------------------------------------
    // Time of day

    property date now: new Date()

    Timer {
        // Colours drift slowly with the sun, so once a minute is plenty.
        interval: 60 * 1000
        repeat: true
        running: true
        onTriggered: root.now = new Date()
    }

    readonly property real dayFactor: {
        const t = root.now;
        const fallback = () => {
            const w = weather.item;
            if (cfg.WeatherLocationFallback && w && w.hasLocation)
                return Sky.dayFactorFromSun(t, w.latitude, w.longitude);
            return Sky.dayFactorFromTimes(t, cfg.SunriseMinutes, cfg.SunsetMinutes, 60);
        };
        switch (cfg.DayNightMode) {
        case Sky.DayNightMode.AlwaysDay:
            return 1;
        case Sky.DayNightMode.AlwaysNight:
            return 0;
        case Sky.DayNightMode.Times:
            return Sky.dayFactorFromTimes(t, cfg.SunriseMinutes, cfg.SunsetMinutes, 60);
        case Sky.DayNightMode.Location:
            return Sky.dayFactorFromSun(t, cfg.Latitude, cfg.Longitude);
        default: {
            const f = nightTime.item ? Sky.dayFactorFromSchedule(nightTime.item.cycles, t.getTime()) : -1;
            return f >= 0 ? f : fallback();
        }
        }
    }

    // ------------------------------------------------------------------
    // Weather

    readonly property int weatherCategory: {
        switch (cfg.WeatherMode) {
        case Sky.WeatherMode.Manual:
            return cfg.ManualWeather;
        case Sky.WeatherMode.Service:
        {
            if (!weather.item)
                return -1;
            const current = Sky.weatherFromIcon(weather.item.conditionIcon);
            return current >= 0 ? current : Sky.weatherFromIcon(weather.item.forecastIcon);
        }
        default:
            return -1;
        }
    }

    // ------------------------------------------------------------------
    // Composition

    readonly property var baseColor: {
        const c = cfg.ColorMode === Sky.ColorMode.Accent ? Kirigami.Theme.highlightColor : cfg.CustomColor;
        return [c.r, c.g, c.b];
    }

    readonly property var colorPalette: Sky.palette(cfg.ColorMode, root.now.getMonth(), cfg.FixedMonth, baseColor)

    readonly property var look: Sky.compose({
        palette: colorPalette,
        dayFactor: dayFactor,
        weather: Sky.weatherModifiers(weatherCategory, cfg.WeatherInfluence / 100),
        speed: cfg.Speed / 100,
        nightSpeed: cfg.NightSpeed / 100,
        amplitude: cfg.WaveHeight / 100,
        waveAlpha: cfg.WaveOpacity / 100,
        sparkles: cfg.SparkleAmount / 100,
        warmth: cfg.TwilightWarmth / 100
    })

    // Plasma's "Accent colour from wallpaper". Only follows day/night phase
    // (not every minute) because an accent change repaints every application.
    // Never provided in accent-colour mode, which would create a feedback loop.
    readonly property bool isDayPhase: dayFactor >= 0.5
    accentColor: {
        if (!cfg.ProvideAccentColor || cfg.ColorMode === Sky.ColorMode.Accent)
            return "transparent";
        const a = Sky.accentFor(colorPalette, isDayPhase);
        return Qt.rgba(a[0], a[1], a[2], 1);
    }

    // Avoid animating from the defaults on startup and while static.
    property bool transitionsEnabled: false
    readonly property bool smooth: transitionsEnabled && animating

    // ------------------------------------------------------------------
    // Animation driver

    property real speed: look.speed
    Behavior on speed {
        enabled: root.smooth
        NumberAnimation { duration: 5000; easing.type: Easing.InOutQuad }
    }

    property double lastTick: 0
    onAnimatingChanged: lastTick = 0

    function tick() {
        const nowMs = Date.now();
        // Clamp dt so a stall (suspend, heavy load) never causes a jump.
        const dt = lastTick > 0 ? Math.min(0.1, (nowMs - lastTick) / 1000) : 0;
        lastTick = nowMs;
        if (dt > 0)
            scene.time = (scene.time + dt * speed) % scene.loopSeconds;
    }

    Timer {
        interval: Math.max(1, Math.round(1000 / Math.max(1, root.frameRate)))
        repeat: true
        running: root.animating && root.frameRate > 0
        onTriggered: root.tick()
    }

    FrameAnimation {
        running: root.animating && root.frameRate === 0
        onTriggered: root.tick()
    }

    // ------------------------------------------------------------------
    // Scene

    XmbScene {
        id: scene
        anchors.fill: parent

        // Start from the wall clock so every screen shows the same phase.
        time: (Date.now() / 1000) % loopSeconds

        colorStart: Qt.rgba(root.look.start[0], root.look.start[1], root.look.start[2], 1)
        colorEnd: Qt.rgba(root.look.end[0], root.look.end[1], root.look.end[2], 1)
        angle: root.look.angle
        amplitude: root.look.amplitude
        turbulence: root.look.turbulence
        waveAlpha: root.look.waveAlpha
        sparklesVisible: root.cfg.ShowSparkles
        sparkleAlpha: root.look.sparkleAlpha
        sparkleDensity: root.look.sparkleDensity
        meshResolution: [48, 96, 160][Math.max(0, Math.min(2, root.cfg.WaveDetail))]
        multisample: root.cfg.Antialiasing

        Behavior on colorStart {
            enabled: root.smooth
            ColorAnimation { duration: 4000 }
        }
        Behavior on colorEnd {
            enabled: root.smooth
            ColorAnimation { duration: 4000 }
        }
        Behavior on angle {
            enabled: root.smooth
            NumberAnimation { duration: 4000 }
        }
        Behavior on amplitude {
            enabled: root.smooth
            NumberAnimation { duration: 5000; easing.type: Easing.InOutQuad }
        }
        Behavior on turbulence {
            enabled: root.smooth
            NumberAnimation { duration: 5000; easing.type: Easing.InOutQuad }
        }
    }

    // ------------------------------------------------------------------
    // Optional integrations, each loaded only when needed. A missing
    // dependency makes its Loader fail and the wallpaper falls back.

    Loader {
        id: nightTime
        active: root.cfg.DayNightMode === Sky.DayNightMode.System
        asynchronous: true
        source: "NightTimeSource.qml"
    }

    Loader {
        id: weather
        active: root.cfg.WeatherMode === Sky.WeatherMode.Service && root.cfg.WeatherSource !== ""
        asynchronous: true
        source: "WeatherSource.qml"
        onLoaded: item.source = Qt.binding(() => root.cfg.WeatherSource)
    }

    Loader {
        id: power
        active: root.cfg.BatteryMode > 0
        asynchronous: true
        source: "PowerSource.qml"
    }

    Loader {
        id: occlusion
        active: !root.inLockScreen && root.cfg.PauseMode > 0
        asynchronous: true
        source: "OcclusionWatcher.qml"
        onLoaded: {
            item.anyWindow = Qt.binding(() => root.cfg.PauseMode === 2);
            item.screenGeometry = Qt.binding(() => Qt.rect(root.Screen.virtualX, root.Screen.virtualY, root.Screen.width, root.Screen.height));
        }
    }

    // ------------------------------------------------------------------
    // Desktop context menu

    contextualActions: [
        PlasmaCore.Action {
            text: root.userPaused ? i18nd(root.domain, "Resume Wave Animation") : i18nd(root.domain, "Pause Wave Animation")
            icon.name: root.userPaused ? "media-playback-start" : "media-playback-pause"
            onTriggered: root.userPaused = !root.userPaused
        }
    ]

    Component.onCompleted: Qt.callLater(() => root.transitionsEnabled = true)
}

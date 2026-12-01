// SPDX-License-Identifier: MIT
//
// Settings page shown in System Settings / "Configure Desktop and Wallpaper".
// Plasma reads and writes the cfg_* properties (see contents/config/main.xml).

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrols as KQuickControls

import "Sky.js" as Sky

Kirigami.FormLayout {
    id: page

    readonly property string domain: "plasma_wallpaper_plasma.wallpaper.xmbwaves"
    function tr(text) {
        return i18nd(domain, text);
    }

    twinFormLayouts: typeof parentLayout !== "undefined" ? parentLayout : []
    property alias formLayout: page

    // Colours
    property int cfg_ColorMode
    property int cfg_FixedMonth
    property color cfg_CustomColor
    // Time of day
    property int cfg_DayNightMode
    property real cfg_Latitude
    property real cfg_Longitude
    property int cfg_SunriseMinutes
    property int cfg_SunsetMinutes
    property int cfg_NightSpeed
    property int cfg_TwilightWarmth
    // Weather
    property int cfg_WeatherMode
    property string cfg_WeatherSource
    property string cfg_WeatherPlace
    property int cfg_ManualWeather
    property int cfg_WeatherInfluence
    property bool cfg_WeatherLocationFallback
    // Animation
    property int cfg_Speed
    property int cfg_WaveHeight
    property int cfg_WaveOpacity
    property bool cfg_ShowSparkles
    property int cfg_SparkleAmount
    // Performance
    property int cfg_FrameRate
    property int cfg_PauseMode
    property int cfg_BatteryMode
    property bool cfg_RespectAnimationSpeed
    property int cfg_WaveDetail
    property bool cfg_Antialiasing
    property bool cfg_ProvideAccentColor

    // A slider with a percentage readout.
    component PercentSlider: RowLayout {
        id: ps
        property int value
        property int from: 0
        property int to: 100
        property int stepSize: 5
        signal moved(int value)
        Layout.fillWidth: true
        Layout.minimumWidth: Kirigami.Units.gridUnit * 16

        QQC2.Slider {
            Layout.fillWidth: true
            from: ps.from
            to: ps.to
            stepSize: ps.stepSize
            snapMode: QQC2.Slider.SnapAlways
            value: ps.value
            onMoved: ps.moved(Math.round(value))
        }
        QQC2.Label {
            text: i18nd(page.domain, "%1%", ps.value)
            Layout.minimumWidth: Kirigami.Units.gridUnit * 2.5
            horizontalAlignment: Text.AlignRight
        }
    }

    // A clock time (minutes after midnight) spin box.
    component TimeSpinBox: QQC2.SpinBox {
        from: 0
        to: 24 * 60 - 15
        stepSize: 15
        editable: true
        textFromValue: (value, locale) => {
            const d = new Date(2000, 0, 1, Math.floor(value / 60), value % 60);
            return d.toLocaleTimeString(locale, Locale.ShortFormat);
        }
        valueFromText: (text, locale) => {
            // Accepts 24-hour ("18:30") and 12-hour ("6:30 PM") input.
            const m = text.match(/(\d{1,2})\D+(\d{2})(?:\s*([AaPp])\.?\s*[Mm]?\.?)?/);
            if (!m)
                return value;
            let h = parseInt(m[1]) % 24;
            if (m[3])
                h = h % 12 + (m[3].toLowerCase() === "p" ? 12 : 0);
            return Math.max(from, Math.min(to, h * 60 + parseInt(m[2])));
        }
    }

    // ------------------------------------------------------------------
    Item {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: page.tr("Colors")
    }

    QQC2.ComboBox {
        implicitContentWidthPolicy: QQC2.ComboBox.WidestText
        Kirigami.FormData.label: page.tr("Color scheme:")
        model: [
            page.tr("Monthly (like the PS3)"),
            page.tr("Fixed month"),
            page.tr("System accent color"),
            page.tr("Custom color")
        ]
        currentIndex: page.cfg_ColorMode
        onActivated: index => page.cfg_ColorMode = index
    }

    QQC2.ComboBox {
        implicitContentWidthPolicy: QQC2.ComboBox.WidestText
        Kirigami.FormData.label: page.tr("Month:")
        visible: page.cfg_ColorMode === Sky.ColorMode.FixedMonth
        model: Array.from({ length: 12 }, (_, i) => Qt.locale().standaloneMonthName(i, Locale.LongFormat))
        currentIndex: page.cfg_FixedMonth - 1
        onActivated: index => page.cfg_FixedMonth = index + 1
    }

    KQuickControls.ColorButton {
        Kirigami.FormData.label: page.tr("Color:")
        visible: page.cfg_ColorMode === Sky.ColorMode.Custom
        color: page.cfg_CustomColor
        dialogTitle: page.tr("Select Wave Background Color")
        onAccepted: page.cfg_CustomColor = color
    }

    // ------------------------------------------------------------------
    Item {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: page.tr("Time of Day")
    }

    QQC2.ComboBox {
        implicitContentWidthPolicy: QQC2.ComboBox.WidestText
        id: dayNightCombo
        Kirigami.FormData.label: page.tr("Day and night:")
        model: [
            page.tr("Follow system (Night Light location or times)"),
            page.tr("Sun position at a location"),
            page.tr("Fixed sunrise and sunset times"),
            page.tr("Always day"),
            page.tr("Always night")
        ]
        currentIndex: page.cfg_DayNightMode
        onActivated: index => page.cfg_DayNightMode = index
    }

    QQC2.Label {
        visible: page.cfg_DayNightMode === Sky.DayNightMode.System
        Layout.fillWidth: true
        Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        wrapMode: Text.WordWrap
        font: Kirigami.Theme.smallFont
        opacity: 0.8
        text: page.tr("Uses the day/night schedule from System Settings (Night Light / day-night wallpapers). If it is unavailable, the weather station's location or the times below are used.")
    }

    QQC2.TextField {
        Kirigami.FormData.label: page.tr("Latitude:")
        visible: page.cfg_DayNightMode === Sky.DayNightMode.Location
        text: page.cfg_Latitude.toFixed(4)
        validator: DoubleValidator { bottom: -90; top: 90; decimals: 6; notation: DoubleValidator.StandardNotation }
        onEditingFinished: page.cfg_Latitude = Number.fromLocaleString(Qt.locale("C"), text.replace(",", "."))
    }

    QQC2.TextField {
        Kirigami.FormData.label: page.tr("Longitude:")
        visible: page.cfg_DayNightMode === Sky.DayNightMode.Location
        text: page.cfg_Longitude.toFixed(4)
        validator: DoubleValidator { bottom: -180; top: 180; decimals: 6; notation: DoubleValidator.StandardNotation }
        onEditingFinished: page.cfg_Longitude = Number.fromLocaleString(Qt.locale("C"), text.replace(",", "."))
    }

    TimeSpinBox {
        Kirigami.FormData.label: page.cfg_DayNightMode === Sky.DayNightMode.System ? page.tr("Fallback sunrise:") : page.tr("Sunrise:")
        visible: page.cfg_DayNightMode === Sky.DayNightMode.Times || page.cfg_DayNightMode === Sky.DayNightMode.System
        value: page.cfg_SunriseMinutes
        onValueModified: page.cfg_SunriseMinutes = value
    }

    TimeSpinBox {
        Kirigami.FormData.label: page.cfg_DayNightMode === Sky.DayNightMode.System ? page.tr("Fallback sunset:") : page.tr("Sunset:")
        visible: page.cfg_DayNightMode === Sky.DayNightMode.Times || page.cfg_DayNightMode === Sky.DayNightMode.System
        value: page.cfg_SunsetMinutes
        onValueModified: page.cfg_SunsetMinutes = value
    }

    PercentSlider {
        Kirigami.FormData.label: page.tr("Night speed:")
        visible: page.cfg_DayNightMode !== Sky.DayNightMode.AlwaysDay
        from: 20
        to: 100
        value: page.cfg_NightSpeed
        onMoved: v => page.cfg_NightSpeed = v
    }

    PercentSlider {
        Kirigami.FormData.label: page.tr("Twilight warmth:")
        visible: page.cfg_DayNightMode < Sky.DayNightMode.AlwaysDay
        value: page.cfg_TwilightWarmth
        onMoved: v => page.cfg_TwilightWarmth = v
    }

    // ------------------------------------------------------------------
    Item {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: page.tr("Weather")
    }

    QQC2.ComboBox {
        implicitContentWidthPolicy: QQC2.ComboBox.WidestText
        Kirigami.FormData.label: page.tr("Weather effects:")
        model: [
            page.tr("Off"),
            page.tr("Live, from KDE weather service"),
            page.tr("Manual")
        ]
        currentIndex: page.cfg_WeatherMode
        onActivated: index => page.cfg_WeatherMode = index
    }

    RowLayout {
        Kirigami.FormData.label: page.tr("Location:")
        visible: page.cfg_WeatherMode === Sky.WeatherMode.Service

        QQC2.Label {
            text: page.cfg_WeatherPlace !== "" ? page.cfg_WeatherPlace : page.tr("Not set")
            opacity: page.cfg_WeatherPlace !== "" ? 1 : 0.7
        }
        QQC2.Button {
            icon.name: "edit-clear"
            visible: page.cfg_WeatherSource !== ""
            display: QQC2.AbstractButton.IconOnly
            text: page.tr("Clear location")
            QQC2.ToolTip.text: text
            QQC2.ToolTip.visible: hovered
            onClicked: {
                page.cfg_WeatherSource = "";
                page.cfg_WeatherPlace = "";
            }
        }
    }

    Loader {
        id: searchLoader
        Kirigami.FormData.label: page.tr("Find location:")
        visible: page.cfg_WeatherMode === Sky.WeatherMode.Service
        active: visible
        Layout.fillWidth: true
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        source: "WeatherLocationSearch.qml"
        onStatusChanged: {
            if (status === Loader.Error)
                console.warn("XMB Waves: weather search unavailable (plasma5support missing?)");
        }
    }

    Connections {
        target: searchLoader.item
        function onPicked(source, place) {
            page.cfg_WeatherSource = source;
            page.cfg_WeatherPlace = place;
        }
    }

    QQC2.Label {
        visible: page.cfg_WeatherMode === Sky.WeatherMode.Service && searchLoader.status === Loader.Error
        text: page.tr("KDE's weather data engine is not installed (plasma5support).")
        wrapMode: Text.WordWrap
        Layout.maximumWidth: Kirigami.Units.gridUnit * 22
    }

    QQC2.CheckBox {
        visible: page.cfg_WeatherMode === Sky.WeatherMode.Service && page.cfg_DayNightMode === Sky.DayNightMode.System
        text: page.tr("Use the station's location for sunrise and sunset when needed")
        checked: page.cfg_WeatherLocationFallback
        onToggled: page.cfg_WeatherLocationFallback = checked
    }

    QQC2.ComboBox {
        implicitContentWidthPolicy: QQC2.ComboBox.WidestText
        Kirigami.FormData.label: page.tr("Conditions:")
        visible: page.cfg_WeatherMode === Sky.WeatherMode.Manual
        model: [
            page.tr("Clear"),
            page.tr("Partly cloudy"),
            page.tr("Cloudy"),
            page.tr("Fog"),
            page.tr("Rain"),
            page.tr("Storm"),
            page.tr("Snow")
        ]
        currentIndex: page.cfg_ManualWeather
        onActivated: index => page.cfg_ManualWeather = index
    }

    PercentSlider {
        Kirigami.FormData.label: page.tr("Influence:")
        visible: page.cfg_WeatherMode !== Sky.WeatherMode.Off
        value: page.cfg_WeatherInfluence
        onMoved: v => page.cfg_WeatherInfluence = v
    }

    // ------------------------------------------------------------------
    Item {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: page.tr("Animation")
    }

    PercentSlider {
        Kirigami.FormData.label: page.tr("Speed:")
        from: 10
        to: 300
        stepSize: 10
        value: page.cfg_Speed
        onMoved: v => page.cfg_Speed = v
    }

    PercentSlider {
        Kirigami.FormData.label: page.tr("Wave height:")
        from: 25
        to: 200
        value: page.cfg_WaveHeight
        onMoved: v => page.cfg_WaveHeight = v
    }

    PercentSlider {
        Kirigami.FormData.label: page.tr("Wave opacity:")
        from: 10
        to: 100
        value: page.cfg_WaveOpacity
        onMoved: v => page.cfg_WaveOpacity = v
    }

    QQC2.CheckBox {
        Kirigami.FormData.label: page.tr("Sparkles:")
        text: page.tr("Show")
        checked: page.cfg_ShowSparkles
        onToggled: page.cfg_ShowSparkles = checked
    }

    PercentSlider {
        Kirigami.FormData.label: page.tr("Sparkle density:")
        enabled: page.cfg_ShowSparkles
        from: 5
        value: page.cfg_SparkleAmount
        onMoved: v => page.cfg_SparkleAmount = v
    }

    // ------------------------------------------------------------------
    Item {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: page.tr("Performance")
    }

    QQC2.ComboBox {
        implicitContentWidthPolicy: QQC2.ComboBox.WidestText
        readonly property var rates: [15, 24, 30, 60, 0]
        Kirigami.FormData.label: page.tr("Frame rate limit:")
        model: [
            page.tr("15 fps (lowest power)"),
            page.tr("24 fps"),
            page.tr("30 fps"),
            page.tr("60 fps"),
            page.tr("Display refresh rate")
        ]
        currentIndex: Math.max(0, rates.indexOf(page.cfg_FrameRate))
        onActivated: index => page.cfg_FrameRate = rates[index]
    }

    QQC2.ComboBox {
        implicitContentWidthPolicy: QQC2.ComboBox.WidestText
        Kirigami.FormData.label: page.tr("Pause animation:")
        model: [
            page.tr("Never"),
            page.tr("While a maximized or full screen window covers it"),
            page.tr("While any window is open on the screen")
        ]
        currentIndex: page.cfg_PauseMode
        onActivated: index => page.cfg_PauseMode = index
    }

    QQC2.ComboBox {
        implicitContentWidthPolicy: QQC2.ComboBox.WidestText
        Kirigami.FormData.label: page.tr("On battery:")
        model: [
            page.tr("No change"),
            page.tr("Limit to 15 fps"),
            page.tr("Pause animation")
        ]
        currentIndex: page.cfg_BatteryMode
        onActivated: index => page.cfg_BatteryMode = index
    }

    QQC2.CheckBox {
        text: page.tr("Pause when animations are disabled system-wide")
        checked: page.cfg_RespectAnimationSpeed
        onToggled: page.cfg_RespectAnimationSpeed = checked
    }

    QQC2.ComboBox {
        implicitContentWidthPolicy: QQC2.ComboBox.WidestText
        Kirigami.FormData.label: page.tr("Wave detail:")
        model: [page.tr("Low"), page.tr("Normal"), page.tr("High")]
        currentIndex: page.cfg_WaveDetail
        onActivated: index => page.cfg_WaveDetail = index
    }

    QQC2.CheckBox {
        Kirigami.FormData.label: page.tr("Quality:")
        text: page.tr("Smooth wave edges (uses more video memory)")
        checked: page.cfg_Antialiasing
        onToggled: page.cfg_Antialiasing = checked
    }

    QQC2.CheckBox {
        Kirigami.FormData.label: page.tr("Integration:")
        text: page.tr("Provide a color for \"Accent color from wallpaper\"")
        enabled: page.cfg_ColorMode !== Sky.ColorMode.Accent
        checked: page.cfg_ProvideAccentColor
        onToggled: page.cfg_ProvideAccentColor = checked
    }
}

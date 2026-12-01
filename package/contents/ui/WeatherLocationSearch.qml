// SPDX-License-Identifier: MIT
//
// Weather station search for the configuration page, using the same
// providers as Plasma's weather widget (plasma5support "weather" engine).
// Loaded through a Loader so the rest of the page keeps working when the
// engine is not installed.

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

ColumnLayout {
    id: search

    readonly property string domain: "plasma_wallpaper_plasma.wallpaper.xmbwaves"

    signal picked(string source, string place)

    // ionName -> display name
    property var providers: ({})
    readonly property bool hasProviders: Object.keys(providers).length > 0
    property var results: []
    property int pending: 0
    readonly property bool busy: pending > 0
    property bool searched: false

    function start(query) {
        const q = query.trim();
        if (q === "" || !hasProviders)
            return;
        for (const s of validator.connectedSources.slice())
            validator.disconnectSource(s);
        results = [];
        searched = true;
        const ions = Object.keys(providers);
        pending = ions.length;
        for (const ion of ions)
            validator.connectSource(ion + "|validate|" + q);
        timeout.restart();
    }

    // "ion|valid|single|place|Name|extra|Id|place|Name2|..." -> results
    function handle(sourceName, value) {
        validator.disconnectSource(sourceName);
        pending = Math.max(0, pending - 1);
        if (pending === 0)
            timeout.stop();
        if (!value)
            return;
        const parts = String(value).split("|");
        if (parts.length < 4 || parts[1] !== "valid")
            return;
        const ion = parts[0];
        const found = results.slice();
        let i = 3;
        while (i < parts.length) {
            if (parts[i] !== "place" || i + 1 >= parts.length) {
                ++i;
                continue;
            }
            const place = parts[i + 1];
            let extra = "";
            i += 2;
            if (i + 1 < parts.length && parts[i] === "extra") {
                extra = parts[i + 1];
                i += 2;
            }
            found.push({
                place: place,
                provider: providers[ion] || ion,
                source: ion + "|weather|" + place + (extra !== "" ? "|" + extra : "")
            });
        }
        results = found;
    }

    P5Support.DataSource {
        engine: "weather"
        connectedSources: ["ions"]
        onNewData: (sourceName, data) => {
            const map = {};
            for (const key in data) {
                const parts = String(data[key]).split("|");
                if (parts.length >= 2)
                    map[parts[1]] = parts[0];
            }
            search.providers = map;
        }
    }

    P5Support.DataSource {
        id: validator
        engine: "weather"
        onNewData: (sourceName, data) => {
            if (data["validate"] !== undefined)
                search.handle(sourceName, data["validate"]);
        }
    }

    Timer {
        id: timeout
        interval: 30000
        onTriggered: {
            for (const s of validator.connectedSources.slice())
                validator.disconnectSource(s);
            search.pending = 0;
        }
    }

    RowLayout {
        Layout.fillWidth: true

        Kirigami.SearchField {
            id: field
            Layout.fillWidth: true
            placeholderText: i18nd(search.domain, "City or place name")
            enabled: search.hasProviders
            autoAccept: false
            onAccepted: search.start(text)
        }

        QQC2.Button {
            icon.name: "search"
            text: i18nd(search.domain, "Search")
            enabled: search.hasProviders && field.text.trim() !== "" && !search.busy
            onClicked: search.start(field.text)
        }
    }

    QQC2.BusyIndicator {
        visible: search.busy
        running: visible
        Layout.alignment: Qt.AlignHCenter
    }

    QQC2.Label {
        visible: !search.hasProviders
        text: i18nd(search.domain, "No weather providers found. Install KDE's weather data engine (plasma5support) to use live weather.")
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }

    QQC2.ScrollView {
        visible: search.results.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(list.contentHeight, Kirigami.Units.gridUnit * 10)

        ListView {
            id: list
            clip: true
            model: search.results
            delegate: QQC2.ItemDelegate {
                required property var modelData
                width: ListView.view.width
                text: modelData.place + "  —  " + modelData.provider
                onClicked: search.picked(modelData.source, modelData.place + " (" + modelData.provider + ")")
            }
        }
    }

    QQC2.Label {
        visible: search.searched && !search.busy && search.results.length === 0
        text: i18nd(search.domain, "No matching places found.")
        opacity: 0.7
    }
}

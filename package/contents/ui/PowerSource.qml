// SPDX-License-Identifier: MIT
//
// Battery state from plasma5support's powermanagement engine (event driven,
// no polling). Loaded through a Loader so a missing engine simply means
// "assume mains power".

import QtQuick
import org.kde.plasma.plasma5support as P5Support

Item {
    id: root

    property bool hasBattery: false
    property bool pluggedIn: true
    readonly property bool onBattery: hasBattery && !pluggedIn

    visible: false

    P5Support.DataSource {
        engine: "powermanagement"
        connectedSources: ["AC Adapter", "Battery"]
        onNewData: (sourceName, data) => {
            if (sourceName === "AC Adapter" && data["Plugged in"] !== undefined)
                root.pluggedIn = !!data["Plugged in"];
            else if (sourceName === "Battery" && data["Has Battery"] !== undefined)
                root.hasBattery = !!data["Has Battery"];
        }
    }
}

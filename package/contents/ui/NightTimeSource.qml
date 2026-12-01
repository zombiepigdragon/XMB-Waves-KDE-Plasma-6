// SPDX-License-Identifier: MIT
//
// Day/night schedule from KNightTime (org.kde.NightTime), the daemon Plasma's
// own day/night wallpapers and Night Light use. It already knows the user's
// location (automatic or manual) or fixed times from System Settings, so no
// extra configuration or network access is needed here.
//
// Loaded through a Loader: on Plasma releases without KNightTime or without
// the org.kde.plasma.workspace.dbus QML module this file fails to load and the
// wallpaper falls back to its own schedule.

import QtQuick
import org.kde.plasma.workspace.dbus as DBus

Item {
    id: root

    // [[noon, morningStart, morningEnd, eveningStart, eveningEnd], ...] in unix ms.
    property var cycles: []
    property int cookie: 0
    // Guards against duplicate subscriptions (startup + service watcher).
    property bool subscribing: false

    readonly property string service: "org.kde.NightTime"
    readonly property string objectPath: "/org/kde/NightTime/Manager"
    readonly property string iface: "org.kde.NightTime.Manager"

    visible: false

    // D-Bus values may arrive wrapped in typed objects ({ value: ... }).
    function unwrap(v) {
        return (v !== null && v !== undefined && typeof v === "object" && v.value !== undefined) ? v.value : v;
    }

    function num(v) {
        return Number(unwrap(v));
    }

    function parse(data) {
        // data: { "Schedule": ("dynamic", [(noon, ms, me, es, ee), ...]) }
        const schedule = data ? unwrap(data["Schedule"]) : undefined;
        if (!schedule || schedule.length < 2 || String(unwrap(schedule[0])) !== "dynamic")
            return;
        const list = unwrap(schedule[1]) || [];
        const parsed = [];
        for (let i = 0; i < list.length; ++i) {
            const c = unwrap(list[i]);
            if (c && c.length >= 5)
                parsed.push([num(c[0]), num(c[1]), num(c[2]), num(c[3]), num(c[4])]);
        }
        cycles = parsed;
    }

    function subscribe() {
        if (subscribing || cookie !== 0)
            return;
        subscribing = true;
        DBus.SessionBus.asyncCall({
            "service": service,
            "path": objectPath,
            "iface": iface,
            "member": "Subscribe",
            // Leave the signature empty: the encoder deduces a{sv} correctly,
            // while an explicit "a{sv}" is sent as an empty message.
            "arguments": [{}]
        }, reply => {
            root.subscribing = false;
            if (!reply.isValid)
                return;
            const result = reply.value || {};
            root.cookie = root.num(result["Cookie"]) | 0;
            root.parse(result);
        }, () => {
            root.subscribing = false;
            root.cycles = [];
        });
    }

    function unsubscribe() {
        if (cookie === 0)
            return;
        DBus.SessionBus.asyncCall({
            "service": service,
            "path": objectPath,
            "iface": iface,
            "member": "Unsubscribe",
            "arguments": [new DBus.uint32(cookie)]
        });
        cookie = 0;
    }

    DBus.SignalWatcher {
        busType: DBus.BusType.Session
        service: root.service
        path: root.objectPath
        iface: root.iface

        function dbusRefreshed(data) {
            root.parse(data);
        }
    }

    DBus.DBusServiceWatcher {
        busType: DBus.BusType.Session
        watchedService: root.service
        onRegisteredChanged: {
            if (registered) {
                root.subscribe();
            } else {
                root.cookie = 0;
                root.cycles = [];
            }
        }
    }

    Component.onCompleted: subscribe()
    Component.onDestruction: unsubscribe()
}

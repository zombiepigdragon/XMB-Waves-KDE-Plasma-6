// SPDX-License-Identifier: MIT
//
// Reports whether this screen's desktop is covered by windows, using Plasma's
// task manager model. Purely event driven: the model notifies window state
// changes, nothing is polled.
//
// Loaded through a Loader only when pausing is enabled.

import QtQuick
import QtQml.Models
import org.kde.taskmanager as TaskManager

Item {
    id: root

    // Geometry of the screen the wallpaper is on (virtual desktop coordinates).
    property rect screenGeometry
    // false: only maximized / full screen windows count; true: any normal window.
    property bool anyWindow: false

    property int coveringWindows: 0
    readonly property bool covered: coveringWindows > 0

    visible: false

    function recount() {
        let n = 0;
        for (let i = 0; i < instantiator.count; ++i) {
            const o = instantiator.objectAt(i);
            if (o && o.covers)
                ++n;
        }
        coveringWindows = n;
    }

    TaskManager.VirtualDesktopInfo {
        id: virtualDesktopInfo
    }

    TaskManager.ActivityInfo {
        id: activityInfo
    }

    TaskManager.TasksModel {
        id: tasksModel
        sortMode: TaskManager.TasksModel.SortDisabled
        groupMode: TaskManager.TasksModel.GroupDisabled
        virtualDesktop: virtualDesktopInfo.currentDesktop
        activity: activityInfo.currentActivity
        screenGeometry: root.screenGeometry
        filterByVirtualDesktop: true
        filterByActivity: true
        filterByScreen: true
    }

    Instantiator {
        id: instantiator
        model: tasksModel
        delegate: QtObject {
            required property var model
            readonly property bool covers: model.IsWindow === true
                && model.IsMinimized !== true
                && model.IsHidden !== true
                && (root.anyWindow || model.IsMaximized === true || model.IsFullScreen === true)
            onCoversChanged: Qt.callLater(root.recount)
        }
        onObjectAdded: Qt.callLater(root.recount)
        onObjectRemoved: Qt.callLater(root.recount)
    }
}

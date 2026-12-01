// SPDX-License-Identifier: MIT
//
// Current conditions from KDE's own weather engine (plasma5support "weather"
// data engine and its BBC / DWD / Environment Canada / NOAA / wetter.com
// providers). No API key or third-party service configuration is needed.
//
// Loaded through a Loader and only while weather is enabled, so nothing is
// fetched otherwise.

import QtQuick
import org.kde.plasma.plasma5support as P5Support

Item {
    id: root

    // "provider|weather|place|extra", as produced by the location search.
    property string source
    property int updateMinutes: 30

    property string conditionIcon: ""
    // Some providers omit current observations; today's forecast icon is the
    // fallback ("Short Forecast Day 0" = "day|icon|summary|high|low|chance").
    property string forecastIcon: ""
    property string conditions: ""
    property real latitude: NaN
    property real longitude: NaN
    readonly property bool hasLocation: !isNaN(latitude) && !isNaN(longitude)

    visible: false

    P5Support.DataSource {
        engine: "weather"
        connectedSources: root.source ? [root.source] : []
        interval: root.updateMinutes * 60 * 1000
        onNewData: (sourceName, data) => {
            if (sourceName !== root.source || !data)
                return;
            if (data["Condition Icon"] !== undefined)
                root.conditionIcon = String(data["Condition Icon"]);
            if (data["Current Conditions"] !== undefined)
                root.conditions = String(data["Current Conditions"]);
            if (data["Short Forecast Day 0"] !== undefined) {
                const fields = String(data["Short Forecast Day 0"]).split("|");
                if (fields.length > 1)
                    root.forecastIcon = fields[1];
            }
            const lat = parseFloat(data["Latitude"]);
            const lon = parseFloat(data["Longitude"]);
            if (!isNaN(lat) && !isNaN(lon)) {
                root.latitude = lat;
                root.longitude = lon;
            }
        }
    }
}

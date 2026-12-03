import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.plasma.private.mpris as Mpris
import org.kde.kirigami as Kirigami

// Panel weather (Open-Meteo, no API key) that hides while a media player shows a track,
// so it fills the media slot (plasmusic-toolbar with showWhenNoMedia=false) when nothing plays.
PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    // without an explicit fullRepresentation Plasma uses this root item and never builds the compact one
    fullRepresentation: Item { Layout.maximumWidth: 1; Layout.maximumHeight: 1 }

    property string temp: ""
    property string glyph: ""
    property string condition: ""

    // same rule plasmusic-toolbar uses for "player ready"
    Mpris.Mpris2Model { id: mpris }
    readonly property bool mediaActive: {
        const p = mpris.currentPlayer;
        return !!(p && (p.track || p.artist || p.album));
    }
    Plasmoid.status: mediaActive ? PlasmaCore.Types.HiddenStatus : PlasmaCore.Types.ActiveStatus

    toolTipMainText: condition + (temp !== "" ? " · " + temp : "")
    toolTipSubText: Plasmoid.configuration.locationName !== "auto" ? Plasmoid.configuration.locationName : ""

    function describe(code, day) {
        // [Nerd Font weather glyph, text] – same glyphs as kittyneon.clock
        if (code === 0) return [day ? "\ue30d" : "\ue32b", "Clear"];
        if (code <= 2) return [day ? "\ue302" : "\ue37e", "Partly cloudy"];
        if (code === 3) return ["\ue312", "Overcast"];
        if (code === 45 || code === 48) return ["\ue313", "Fog"];
        if (code >= 51 && code <= 57) return ["\ue318", "Drizzle"];
        if (code >= 61 && code <= 67) return ["\ue318", "Rain"];
        if (code >= 71 && code <= 77) return ["\ue31a", "Snow"];
        if (code >= 80 && code <= 82) return ["\ue319", "Showers"];
        if (code >= 85 && code <= 86) return ["\ue35e", "Snow showers"];
        if (code >= 95) return ["\ue31d", "Thunderstorm"];
        return ["\ue312", ""];
    }
    function fetchWeather() {
        const url = "https://api.open-meteo.com/v1/forecast?latitude=" + Plasmoid.configuration.latitude
                  + "&longitude=" + Plasmoid.configuration.longitude + "&current=temperature_2m,weather_code,is_day";
        const x = new XMLHttpRequest();
        x.onreadystatechange = function () {
            if (x.readyState !== XMLHttpRequest.DONE) return;
            if (x.status !== 200) { console.warn("kittyneon.weather: request failed", x.status); return; }
            try {
                const c = JSON.parse(x.responseText).current;
                const d = root.describe(c.weather_code, c.is_day === 1);
                root.glyph = d[0]; root.condition = d[1];
                root.temp = Math.round(c.temperature_2m) + "°C";
            } catch (e) { console.warn("kittyneon.weather:", e); }
        };
        x.open("GET", url);
        x.send();
    }
    // every 30 min; retry after 1 min while there is no value yet (e.g. network not up at login)
    Timer { interval: root.temp === "" ? 60 * 1000 : 30 * 60 * 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.fetchWeather() }
    Connections {
        target: Plasmoid.configuration
        function onLatitudeChanged() { root.fetchWeather(); }
        function onLongitudeChanged() { root.fetchWeather(); }
    }

    compactRepresentation: Item {
        Layout.preferredWidth: row.implicitWidth + Kirigami.Units.smallSpacing * 2
        Layout.minimumWidth: Layout.preferredWidth
        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing
            PC3.Label {
                text: root.glyph
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 1.25
                color: Kirigami.Theme.highlightColor
            }
            PC3.Label { text: root.temp }
        }
    }
}

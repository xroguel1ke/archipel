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
    property string outlook: ""

    // same rule plasmusic-toolbar uses for "player ready"
    Mpris.Mpris2Model { id: mpris }
    readonly property bool mediaActive: {
        const p = mpris.currentPlayer;
        return !!(p && (p.track || p.artist || p.album));
    }
    Plasmoid.status: mediaActive ? PlasmaCore.Types.HiddenStatus : PlasmaCore.Types.ActiveStatus

    toolTipMainText: condition + (temp !== "" ? " · " + temp : "") + (outlook !== "" ? " · " + outlook : "")
    toolTipSubText: Plasmoid.configuration.locationName !== "auto" ? Plasmoid.configuration.locationName : ""

    function describe(code, day) {
        // [Nerd Font weather glyph, text] – same glyphs as kittyneon.clock
        if (code === 0) return [day ? "\ue30d" : "\ue32b", i18nc("Current weather", "Clear")];
        if (code <= 2) return [day ? "\ue302" : "\ue37e", i18nc("Current weather", "Partly cloudy")];
        if (code === 3) return ["\ue312", i18nc("Current weather", "Overcast")];
        if (code === 45 || code === 48) return ["\ue313", i18nc("Current weather", "Fog")];
        if (code >= 51 && code <= 57) return ["\ue318", i18nc("Current weather", "Drizzle")];
        if (code >= 61 && code <= 67) return ["\ue318", i18nc("Current weather", "Rain")];
        if (code >= 71 && code <= 77) return ["\ue31a", i18nc("Current weather", "Snow")];
        if (code >= 80 && code <= 82) return ["\ue319", i18nc("Current weather", "Showers")];
        if (code >= 85 && code <= 86) return ["\ue35e", i18nc("Current weather", "Snow showers")];
        if (code >= 95) return ["\ue31d", i18nc("Current weather", "Thunderstorm")];
        return ["\ue312", ""];
    }
    // short look at the next hours: "Rain by 21:00", "Clearing up", "Clear night", ...
    function makeOutlook(cur, h) {
        const wet = c => (c >= 51 && c <= 67) || (c >= 80 && c <= 82);
        const snowy = c => (c >= 71 && c <= 77) || c === 85 || c === 86;
        const at = i => new Date(h.time[i]).toLocaleTimeString(Qt.locale(), Locale.ShortFormat);  // local time, locale format
        const n = h.time.length;
        for (let i = 1; i < n; i++)
            if (h.weather_code[i] >= 95) return i === 1 ? i18n("Storms ahead") : i18nc("%1 = time", "Storms by %1", at(i));
        if (wet(cur.weather_code) || snowy(cur.weather_code)) {
            for (let i = 1; i < n; i++)
                if (!wet(h.weather_code[i]) && !snowy(h.weather_code[i]) && h.precipitation_probability[i] < 40)
                    return i <= 2 ? i18n("Clearing up") : i18nc("%1 = time", "Dry by %1", at(i));
            return snowy(cur.weather_code) ? i18n("Snow continues") : i18n("Rain continues");
        }
        for (let i = 1; i < n; i++) {
            const c = h.weather_code[i];
            if (wet(c) || snowy(c) || h.precipitation_probability[i] >= 60)
                if (snowy(c)) return i === 1 ? i18n("Snow soon") : i18nc("%1 = time", "Snow by %1", at(i));
            return i === 1 ? i18n("Rain soon") : i18nc("%1 = time", "Rain by %1", at(i));
        }
        const temps = h.temperature_2m.slice(1);
        if (cur.temperature_2m > 0 && Math.min(...temps) <= 0) return cur.is_day ? i18n("Freezing later") : i18n("Frost tonight");
        if (Math.max(...h.precipitation_probability.slice(1)) >= 35) return i18n("Chance of showers");
        if (Math.max(...temps) - cur.temperature_2m >= 5) return i18n("Warming up");
        if (cur.temperature_2m - Math.min(...temps) >= 5) return i18n("Getting colder");
        const codes = h.weather_code.slice(1);
        const share = f => codes.filter(f).length / codes.length;
        const day = cur.is_day === 1;
        if (share(c => c === 45 || c === 48) >= 0.5) return i18n("Foggy");
        if (share(c => c <= 1) >= 0.6) return day ? i18n("Sunny day") : i18n("Clear night");
        if (share(c => c === 3) >= 0.6) return day ? i18n("Grey day") : i18n("Cloudy night");
        return day ? i18n("Sun and clouds") : i18n("Some clouds");
    }
    function fetchWeather() {
        const url = "https://api.open-meteo.com/v1/forecast?latitude=" + Plasmoid.configuration.latitude
                  + "&longitude=" + Plasmoid.configuration.longitude + "&current=temperature_2m,weather_code,is_day"
                  + "&hourly=weather_code,precipitation_probability,temperature_2m&forecast_hours=7&timezone=auto";
        const x = new XMLHttpRequest();
        x.onreadystatechange = function () {
            if (x.readyState !== XMLHttpRequest.DONE) return;
            if (x.status !== 200) { console.warn("kittyneon.weather: request failed", x.status); return; }
            try {
                const r = JSON.parse(x.responseText), c = r.current;
                const d = root.describe(c.weather_code, c.is_day === 1);
                root.glyph = d[0]; root.condition = d[1];
                root.temp = Math.round(c.temperature_2m) + "°C";
                try { root.outlook = root.makeOutlook(c, r.hourly); } catch (e) { root.outlook = ""; }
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
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.5
                color: Kirigami.Theme.highlightColor
            }
            PC3.Label {
                text: root.temp
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.2
                font.weight: Font.DemiBold
            }
            PC3.Label {
                visible: root.outlook !== ""
                text: "· " + root.outlook
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.2
                opacity: 0.85
            }
        }
    }
}

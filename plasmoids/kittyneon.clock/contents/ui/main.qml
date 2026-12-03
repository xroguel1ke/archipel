import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    property date now: new Date()
    property string temp: ""
    property string glyph: ""

    readonly property bool showInfo: Plasmoid.configuration.showInfo
    readonly property bool showWeather: Plasmoid.configuration.showWeather

    // only touch `now` when the minute changes: the shadow effect re-renders on every text change
    // (cheap 2 s check instead of a 1 s redraw; also catches up right after suspend)
    Timer {
        interval: 2000; running: true; repeat: true
        onTriggered: {
            const d = new Date();
            if (d.getMinutes() !== root.now.getMinutes() || d.getHours() !== root.now.getHours() || d.getDate() !== root.now.getDate())
                root.now = d;
        }
    }

    // ---- weather from Open-Meteo (no account / API key needed)
    function weatherGlyph(code, day) {
        // Nerd Font weather icons
        if (code === 0) return day ? "" : "";               // clear
        if (code <= 2) return day ? "" : "";                // partly cloudy
        if (code === 3) return "";                                // overcast
        if (code === 45 || code === 48) return "";                // fog
        if (code >= 51 && code <= 67) return "";                  // drizzle / rain
        if (code >= 71 && code <= 77) return "";                  // snow
        if (code >= 80 && code <= 82) return "";                  // showers
        if (code >= 85 && code <= 86) return "";                  // snow showers
        if (code >= 95) return "";                                // thunderstorm
        return "";
    }
    function fetchWeather() {
        if (!showWeather) return;
        const url = "https://api.open-meteo.com/v1/forecast?latitude=" + Plasmoid.configuration.latitude
                  + "&longitude=" + Plasmoid.configuration.longitude + "&current=temperature_2m,weather_code,is_day";
        const x = new XMLHttpRequest();
        x.onreadystatechange = function () {
            if (x.readyState !== XMLHttpRequest.DONE) return;
            if (x.status !== 200) { console.warn("kittyneon.clock: weather request failed", x.status); return; }
            try {
                const c = JSON.parse(x.responseText).current;
                root.temp = Math.round(c.temperature_2m) + "°C";
                root.glyph = root.weatherGlyph(c.weather_code, c.is_day === 1);
            } catch (e) { console.warn("kittyneon.clock weather:", e); }
        };
        x.open("GET", url);
        x.send();
    }
    Component.onCompleted: Qt.callLater(fetchWeather)
    Timer { interval: 30 * 60 * 1000; running: root.showWeather; repeat: true; triggeredOnStart: true; onTriggered: root.fetchWeather() }
    Connections {
        target: Plasmoid.configuration
        function onLatitudeChanged() { root.fetchWeather(); }
        function onLongitudeChanged() { root.fetchWeather(); }
        function onShowWeatherChanged() { root.fetchWeather(); }
    }

    fullRepresentation: Item {
        id: box
        Layout.preferredWidth: 600
        Layout.preferredHeight: 190

        Item {
            id: content
            anchors.fill: parent
            visible: false

            Text {
                id: t
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                text: Qt.formatTime(root.now, "hh:mm")
                font.family: "Orbitron"
                font.weight: Font.Bold
                font.pixelSize: Math.min(box.height * (root.showInfo ? 0.62 : 0.8), box.width / 3.4)
                color: Kirigami.Theme.textColor
            }
            Text {
                // one centered line: date · weather glyph (accent color) temperature
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: t.bottom
                anchors.topMargin: -box.height * 0.03
                width: box.width
                horizontalAlignment: Text.AlignHCenter
                visible: root.showInfo
                textFormat: Text.StyledText
                // day and month names in the system language (not the Formats/LC_TIME locale), written
                // the way that language writes a date
                readonly property var ui: Qt.locale(Qt.locale().uiLanguages[0] || "en_US")
                readonly property var fmt: ({ de: "dddd · d. MMMM", es: "dddd · d 'de' MMMM", pt: "dddd · d 'de' MMMM",
                                              fr: "dddd · d MMMM", it: "dddd · d MMMM", ru: "dddd · d MMMM",
                                              en: ui.name === "en_US" ? "dddd · MMMM d" : "dddd · d MMMM" })
                readonly property string date: ui.toString(root.now, fmt[ui.name.split("_")[0]] || "dddd · d MMMM").toUpperCase()
                readonly property bool hasWeather: root.showWeather && root.temp !== ""
                text: date + (hasWeather
                      ? "  ·  <font face=\"JetBrainsMono Nerd Font\" color=\"" + Kirigami.Theme.highlightColor + "\">"
                        + root.glyph + "</font> " + root.temp : "")
                font.family: "Orbitron"
                font.weight: Font.DemiBold
                font.letterSpacing: 2
                font.pixelSize: Math.max(12, box.height * 0.11)
                color: Kirigami.Theme.textColor
                opacity: 0.92
            }
        }
        // halo in the opposite color of the text: dark shadow in dark mode, light glow in light mode
        MultiEffect {
            anchors.fill: content
            source: content
            shadowEnabled: true
            shadowColor: Kirigami.Theme.backgroundColor
            shadowBlur: 0.8
            shadowOpacity: 0.7
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0
        }
    }
}

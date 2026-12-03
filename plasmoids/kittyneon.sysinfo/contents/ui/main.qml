import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.ksysguard.sensors as Sensors
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    // marker colors from the Kitty Neon palette (kittyneon writes them); theme colors as fallback
    readonly property var dots: {
        try { return JSON.parse(Plasmoid.configuration.dotColors || "[]"); } catch (e) { return []; }
    }
    // decimal separator from the number format setting (was always a comma)
    function gib(b) { return Number(b / 1073741824).toLocaleString(Qt.locale(), "f", 1); }
    // VRAM only when the GPU reports it (Intel iGPUs share RAM -> no value / NaN)
    function vramText() {
        const u = vram.value, t = vramT.value;
        if (!isFinite(u) || !isFinite(t) || t <= 0) return "";
        return " · " + gib(u) + "/" + gib(t) + " GiB";
    }
    function n(v) { return Math.round(v || 0); }
    function uptime(s) {
        s = s || 0;
        return Math.floor(s / 3600) + "h " + String(Math.floor((s % 3600) / 60)).padStart(2, "0") + "m";
    }

    Sensors.Sensor { id: cpu;   sensorId: "cpu/all/usage";              updateRateLimit: 2000 }
    Sensors.Sensor { id: cpuT;  sensorId: "cpu/all/averageTemperature"; updateRateLimit: 2000 }
    Sensors.Sensor { id: gpu;   sensorId: "gpu/gpu0/usage";             updateRateLimit: 2000 }
    Sensors.Sensor { id: gpuT;  sensorId: "gpu/gpu0/temperature";       updateRateLimit: 2000 }
    Sensors.Sensor { id: vram;  sensorId: "gpu/gpu0/usedVram";          updateRateLimit: 2000 }
    Sensors.Sensor { id: vramT; sensorId: "gpu/gpu0/totalVram";         updateRateLimit: 60000 }
    Sensors.Sensor { id: ram;   sensorId: "memory/physical/used";       updateRateLimit: 2000 }
    Sensors.Sensor { id: ramT;  sensorId: "memory/physical/total";      updateRateLimit: 60000 }
    Sensors.Sensor { id: up;    sensorId: "os/system/uptime";           updateRateLimit: 30000 }

    fullRepresentation: Item {
        Layout.preferredWidth: grid.implicitWidth + 16
        Layout.preferredHeight: grid.implicitHeight + 16
        Layout.minimumWidth: Layout.preferredWidth
        Layout.minimumHeight: Layout.preferredHeight

        GridLayout {
            id: grid
            // top-left in the widget area with equal margins, so the gap to the screen edge is the
            // same at the top and on the left (centered, it depended on the widget size)
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: 8
            anchors.topMargin: 5   // the line height adds ~3 px above the first row
            columns: 3
            columnSpacing: 10
            rowSpacing: 4
            visible: false

            component Dot: Rectangle { width: 4; height: 16; radius: 2 }
            component Lbl: PC3.Label {
                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 15; font.weight: Font.Bold
                color: Kirigami.Theme.textColor
            }
            component Val: PC3.Label {
                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 15; font.weight: Font.Medium
                color: Kirigami.Theme.textColor
            }

            Dot { color: root.dots[0] || Kirigami.Theme.highlightColor }     Lbl { text: i18nc("Short label", "CPU") } Val { text: root.n(cpu.value) + "% · " + root.n(cpuT.value) + "°C" }
            Dot { color: root.dots[1] || Kirigami.Theme.linkColor }          Lbl { text: i18nc("Short label", "GPU") } Val { text: root.n(gpu.value) + "%" + (gpuT.value > 0 ? " · " + root.n(gpuT.value) + "°C" : "") + root.vramText() }
            Dot { color: root.dots[2] || Kirigami.Theme.positiveTextColor }  Lbl { text: i18nc("Short label", "RAM") } Val { text: root.gib(ram.value) + "/" + root.gib(ramT.value) + " GiB" }
            Dot { color: root.dots[3] || Kirigami.Theme.neutralTextColor }   Lbl { text: i18nc("Short label for system uptime", "UP") }  Val { text: root.uptime(up.value) }
        }
        // weicher Lichthof in der Gegenfarbe zur Schrift – lesbar auf jedem Wallpaper, ohne Kasten
        MultiEffect {
            anchors.fill: grid
            source: grid
            shadowEnabled: true
            shadowColor: Kirigami.Theme.backgroundColor
            shadowBlur: 0.6
            shadowOpacity: 0.9
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0
        }
    }
}

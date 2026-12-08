import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.plasma.workspace.calendar as PlasmaCalendar
import org.kde.kirigami as Kirigami

// Panel clock. KDE's digital clock turns a fixed font size into pixels via the screen's *physical*
// pixel density, so the same setting is tiny on a large 4K TV and big on a small laptop panel.
// This one sizes the text from the panel thickness (logical pixels), so it looks the same on every
// screen and scale, also with two screens side by side.
PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    property date now: new Date()

    // only touch `now` when the minute changes (cheap 2 s check, also catches up after suspend)
    Timer {
        interval: 2000; running: true; repeat: true
        onTriggered: {
            const d = new Date();
            if (d.getMinutes() !== root.now.getMinutes() || d.getHours() !== root.now.getHours() || d.getDate() !== root.now.getDate())
                root.now = d;
        }
    }

    readonly property var ui: Qt.locale(Qt.locale().uiLanguages[0] || "en_US")
    toolTipMainText: ui.toString(root.now, "dddd")
    toolTipSubText: ui.toString(root.now, Locale.LongFormat).replace(/^[^,]*,\s*/, "")

    compactRepresentation: MouseArea {
        id: compact
        readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
        // 0.30 of the panel thickness: level with the tray icons (14 px in a 46 px panel)
        readonly property real thickness: vertical ? width : height
        Layout.minimumWidth: vertical ? 0 : label.implicitWidth + Kirigami.Units.smallSpacing * 2
        Layout.preferredWidth: Layout.minimumWidth
        Layout.minimumHeight: vertical ? label.implicitHeight + Kirigami.Units.smallSpacing * 2 : 0
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded

        Text {
            id: label
            anchors.centerIn: parent
            text: Qt.formatTime(root.now, Qt.locale().timeFormat(Locale.ShortFormat).replace(/:ss|\.ss/, ""))
            font.family: "Orbitron"
            font.weight: Font.DemiBold
            font.pixelSize: Math.max(8, Math.round(compact.thickness * 0.30))
            color: Kirigami.Theme.textColor
        }
    }

    fullRepresentation: Item {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.preferredHeight: Kirigami.Units.gridUnit * 20
        Layout.minimumWidth: Kirigami.Units.gridUnit * 16
        Layout.minimumHeight: Kirigami.Units.gridUnit * 16

        PlasmaCalendar.MonthView {
            id: month
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            borderOpacity: 0.25
            today: root.now
            firstDayOfWeek: Qt.locale().firstDayOfWeek
        }
        // back to the current month whenever the popup opens
        Connections {
            target: root
            function onExpandedChanged() { if (root.expanded) month.resetToToday(); }
        }
    }
}

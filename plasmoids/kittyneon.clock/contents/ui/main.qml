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

    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }

    fullRepresentation: Item {
        Layout.preferredWidth: 560
        Layout.preferredHeight: 150

        Text {
            id: t
            anchors.centerIn: parent
            text: Qt.formatTime(root.now, "hh:mm")
            font.family: "Orbitron"
            font.weight: Font.Bold
            font.pixelSize: Math.min(parent.height * 0.8, parent.width / 3.4)
            color: Kirigami.Theme.textColor
            visible: false
        }
        // Lichthof immer in der Gegenfarbe zur Schrift (dunkel: dunkler Schatten, hell: heller Schein)
        MultiEffect {
            anchors.fill: t
            source: t
            shadowEnabled: true
            shadowColor: Kirigami.Theme.backgroundColor
            shadowBlur: 0.8
            shadowOpacity: 0.7
            shadowVerticalOffset: 0
            shadowHorizontalOffset: 0
        }
    }
}

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Effects
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: root

    readonly property string cli: "@HOME@/.local/bin/archipel"
    property var st: ({ auto: false, palette: "", wallpaper: "", wallpapers: [], palettes: [] })
    property bool busy: false
    property string filter: ""
    property bool previewed: false
    property bool committed: false
    property string previewPath: ""
    property bool open: false
    property bool showSettings: false
    property double closedAt: 0

    // Maße wie Caelestia (launcher.wallpaperWidth 280, Nachbarn 80 %, max. 9 Karten)
    readonly property int wallWidth: 300
    readonly property int pad: 12
    readonly property int itemWidth: wallWidth * 0.8 + pad * 2
    readonly property int maxItems: 9

    // Liste nur neu aufbauen, wenn sich die Wallpaper wirklich ändern (sonst werden alle Karten neu erzeugt)
    property var walls: []
    property var thumbs: ({})
    readonly property var shown: {
        const f = filter.toLowerCase();
        return walls.filter(w => f === "" || w.toLowerCase().split("/").pop().includes(f));
    }

    Plasmoid.icon: "archipel"
    preferredRepresentation: compactRepresentation
    activationTogglesExpanded: false
    fullRepresentation: Item { Layout.maximumWidth: 1; Layout.maximumHeight: 1 }
    onExpandedChanged: if (expanded) expanded = false
    Connections {
        target: Plasmoid
        function onActivated() {
            if (!root.open && Date.now() - root.closedAt < 400) return;
            root.open = !root.open;
        }
    }
    toolTipMainText: i18n("Wallpaper & Colors")
    toolTipSubText: "Meta+Space"

    // ---- building blocks of the switcher: one look for every control
    // pill-shaped toggle
    component Chip: Rectangle {
        id: chip
        property alias text: chipLabel.text
        property bool checked: false
        property string tip: ""
        signal clicked()
        implicitWidth: chipLabel.implicitWidth + 28
        implicitHeight: 30
        radius: height / 2
        opacity: enabled ? 1 : 0.4
        readonly property color hl: Kirigami.Theme.highlightColor
        readonly property color fg: Kirigami.Theme.textColor
        color: checked ? Qt.rgba(hl.r, hl.g, hl.b, chipMa.containsMouse ? 0.34 : 0.24)
                       : Qt.rgba(fg.r, fg.g, fg.b, chipMa.containsMouse ? 0.13 : 0.07)
        border.width: 1
        border.color: checked ? Qt.rgba(hl.r, hl.g, hl.b, 0.9) : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        PC3.Label { id: chipLabel; anchors.centerIn: parent; opacity: chip.checked ? 1 : 0.8 }
        MouseArea { id: chipMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.clicked() }
        PC3.ToolTip { text: chip.tip; visible: chip.tip !== "" && chipMa.containsMouse }
    }
    // round, single-colored icon button
    component IconBtn: Rectangle {
        id: ib
        property string icon: ""
        property string tip: ""
        property bool checked: false
        property int size: 30
        signal clicked()
        implicitWidth: size; implicitHeight: size
        radius: size / 2
        readonly property color hl: Kirigami.Theme.highlightColor
        readonly property color fg: Kirigami.Theme.textColor
        color: checked ? Qt.rgba(hl.r, hl.g, hl.b, 0.24) : Qt.rgba(fg.r, fg.g, fg.b, ibMa.containsMouse ? 0.13 : 0)
        Behavior on color { ColorAnimation { duration: 120 } }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.small; height: width
            source: ib.icon
            isMask: true
            color: Kirigami.Theme.textColor
            opacity: ibMa.containsMouse || ib.checked ? 1 : 0.7
        }
        MouseArea { id: ibMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ib.clicked() }
        PC3.ToolTip { text: ib.tip; visible: ib.tip !== "" && ibMa.containsMouse }
    }

    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }
    function exec(cmd) { busy = true; runner.connectSource(cmd); }
    function refresh() { runner.connectSource(cli + " status"); }
    function nice(path) {
        return path.split("/").pop().replace(/\.[^.]+$/, "").replace(/[-_]+/g, " ");
    }

    P5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source);
            if (source.endsWith(" status")) {
                try {
                    const d = JSON.parse(data["stdout"]);
                    if (JSON.stringify(d.wallpapers) !== JSON.stringify(root.walls)) root.walls = d.wallpapers;
                    root.thumbs = d.thumbs || {};
                    root.st = d;
                    if (!styleTimer.running) root.pendingStyle = -1;
                    // a preview left over from before (plasmashell restarted while the switcher was open): undo it
                    if (!root.open && d.previewPending && !root.closing) runner.connectSource(root.cli + " session cancel");
                } catch (e) { console.warn(e); }
            } else if (source.indexOf(" preview ") >= 0 || source.endsWith(" revert") || source.endsWith(" session begin")) {
                // Vorschau: nichts neu laden, damit das Karussell flüssig bleibt; Fokus sichern
                if (root.open && dlg.active) full.forceActiveFocus();   // never re-activate: a click outside must win
            } else {
                if (source.endsWith(" session cancel") || source.indexOf(" session commit") >= 0) root.closing = false;
                root.busy = false;
                root.refresh();
            }
        }
    }

    Component.onCompleted: refresh()
    // Tastenkürzel/Klick öffnen unser eigenes, mittig platziertes Fenster statt des Plasma-Popups
    onOpenChanged: {
        if (open) {
            filter = ""; previewed = false; committed = false; previewPath = "";
            runner.connectSource(cli + " session begin");
            refresh();
        } else {
            previewTimer.stop(); colorPreviewTimer.stop(); styleTimer.stop(); deactivateTimer.stop();
            // Enter commits; Esc, Meta+Space and a click outside undo everything changed while open
            if (!committed) { closing = true; exec(cli + " session cancel"); }
            previewed = false;
        }
    }

    // ↑ / ↓: cycle the color style; applied after a short pause so quick presses don't queue up
    property int pendingStyle: -1
    function styleStep(d) {
        const list = st.styles || [];
        if (!list.length || !st.auto) return;
        const cur = pendingStyle >= 0 ? pendingStyle : Math.max(0, list.findIndex(s => s.id === (st.style || "neon")));
        pendingStyle = (cur + d + list.length) % list.length;
        styleTimer.restart();
    }
    Timer {
        id: styleTimer
        interval: 450
        onTriggered: {
            const it = (root.st.styles || [])[root.pendingStyle];
            if (it) root.exec(root.cli + " style " + it.id);
        }
    }

    function preview(path) {
        if (!open || committed) return;
        previewPath = path;
        previewTimer.restart();
        colorPreviewTimer.restart();
    }
    function commit(path) {
        previewTimer.stop();
        colorPreviewTimer.stop();
        committed = true;
        closing = true;
        // a style picked with ↑ ↓ that is still waiting is applied too
        const it = styleTimer.running ? (st.styles || [])[pendingStyle] : null;
        styleTimer.stop();
        exec(cli + " wallpaper " + q(path) + (it ? " && " + cli + " style " + it.id : "") + " && " + cli + " session commit");
        open = false;
    }

    // close when the user clicks somewhere else (another window or the desktop becomes active)
    property double openedAt: 0
    property bool closing: false
    property bool wasActive: false      // the switcher window got the focus once since opening
    TaskManager.TasksModel {
        id: tasksModel
        onActiveTaskChanged: {
            if (root.open && root.wasActive) deactivateTimer.restart();
        }
    }

    Timer {
        id: deactivateTimer
        interval: 120
        onTriggered: {
            if (dlg.active || !root.open) return;
            root.open = false;
        }
    }

    // right after opening: activate the window and focus the carousel a few times (the window may map late)
    Timer {
        id: focusKick
        property int count: 0
        interval: 80
        repeat: true
        onTriggered: {
            dlg.requestActivate();
            full.forceActiveFocus();
            if (++count >= 8) stop();
        }
    }

    // Fokus-Wächter: holt den Tastaturfokus zurück, falls ein Theme-Wechsel ihn verschiebt
    Timer {
        interval: 400
        repeat: true
        running: root.open
        onTriggered: {
            if (cityField.activeFocus || false) return;
            // only keep keyboard focus inside the switcher; never re-activate it (a click outside must close it)
            if (root.open && !full.activeFocus && !cityField.activeFocus) full.forceActiveFocus();
        }
    }

    // Two-stage preview: switching the color scheme freezes plasmashell (and with it this switcher)
    // for 1-2 s, so while browsing only the wallpaper changes; the colors follow once you stay on a card (0.7 s).
    Timer {
        id: previewTimer
        interval: 350
        onTriggered: {
            if (root.previewPath === "") return;
            if (root.previewPath === root.st.wallpaper && !root.previewed) return;
            root.previewed = true;
            runner.connectSource(root.cli + " preview --wallpaper-only " + root.q(root.previewPath));
        }
    }
    Timer {
        id: colorPreviewTimer
        interval: 700
        onTriggered: {
            if (root.previewPath === "" || !root.previewed) return;
            runner.connectSource(root.cli + " preview " + root.q(root.previewPath));
        }
    }

    compactRepresentation: Item {
        // just the icon: the panel colorizer already adds a margin around every widget, extra
        // padding here made the gap to the tray icons larger than the gaps between them
        Layout.minimumWidth: Kirigami.Units.iconSizes.small
        Layout.maximumWidth: Layout.minimumWidth
        // clickable where the icon is drawn (it sits 9 px to the right, inside the colorizer margin)
        MouseArea {
            id: iconMa
            anchors.fill: icon
            anchors.margins: -4
            hoverEnabled: true
            onClicked: {
                // a click on the icon while open first deactivates the switcher (closes it): don't reopen
                if (!root.open && Date.now() - root.closedAt < 400) return;
                root.open = !root.open;
            }
        }
        Kirigami.Icon {
            id: icon
            anchors.centerIn: parent
            // the colorizer's margins (widget + tray) still leave a wider gap than between the tray
            // icons: draw the icon that much closer to the tray
            anchors.horizontalCenterOffset: 9
            width: Kirigami.Units.iconSizes.small
            height: width
            opacity: iconMa.containsMouse || root.open ? 1 : 0.6
            source: Qt.resolvedUrl("../images/archipel-symbolic.svg")
            isMask: true
            color: Kirigami.Theme.textColor
            active: iconMa.containsMouse
        }
    }

    PlasmaCore.Dialog {
        id: dlg
        visible: root.open
        location: PlasmaCore.Types.Floating
        flags: Qt.WindowStaysOnTopHint
        // close on click outside – except while our own dropdown is open or the city field is edited
        hideOnWindowDeactivate: false
        // a click outside (another window, the desktop, the panel) takes the focus away: close
        onActiveChanged: {
            if (active) { focusKick.stop(); root.wasActive = true; full.forceActiveFocus(); }
            else if (root.open && root.wasActive) deactivateTimer.restart();
        }
        readonly property rect scr: Plasmoid.containment.screenGeometry
        x: scr.x + Math.round((scr.width - width) / 2)
        y: scr.y + scr.height - height - 62
        onVisibleChanged: {
            if (visible) {
                root.openedAt = Date.now();
                root.wasActive = false;
                // always open on the current wallpaper (an earlier browse left "moved" set)
                view.moved = false;
                view.syncToCurrent();
                focusKick.count = 0;
                focusKick.start();
            } else {
                root.closedAt = Date.now();
                root.open = false;
            }
        }
        mainItem: FocusScope {
            id: full

            // ungerade Anzahl, damit die aktuelle Karte in der Mitte steht
            readonly property int numItems: {
                const screenW = Screen.width > 0 ? Screen.width : 1920;
                const fit = Math.floor((screenW - 160) / root.itemWidth);
                let v = Math.min(fit, root.maxItems, root.shown.length);
                if (v === 2) return 1;
                if (v > 1 && v % 2 === 0) return v - 1;
                return Math.max(v, 1);
            }

            width: Math.max(Kirigami.Units.gridUnit * 30, numItems * root.itemWidth)
            readonly property int cardsHeight: root.wallWidth * 9 / 16 + 22
            height: col.implicitHeight
            focus: true
            HoverHandler { id: hover }

            function step(d) {
                view.moved = true;
                if (d > 0) view.incrementCurrentIndex(); else view.decrementCurrentIndex();
            }
            // mouse wheel / touchpad: one step per wheel notch (120), also for high-resolution wheels
            property real wheelAcc: 0
            function wheelSteps(ev, fn) {
                const d = Math.abs(ev.angleDelta.y) >= Math.abs(ev.angleDelta.x) ? ev.angleDelta.y : ev.angleDelta.x;
                wheelAcc += d;
                while (wheelAcc >= 120) { wheelAcc -= 120; fn(-1); }
                while (wheelAcc <= -120) { wheelAcc += 120; fn(1); }
            }
            // mouse side buttons: back = previous, forward = next wallpaper
            TapHandler {
                acceptedButtons: Qt.BackButton | Qt.ForwardButton
                onTapped: (pt, button) => full.step(button === Qt.ForwardButton ? 1 : -1)
            }

            Keys.onLeftPressed: step(-1)
            Keys.onRightPressed: step(1)
            Keys.onUpPressed: root.styleStep(-1)
            Keys.onDownPressed: root.styleStep(1)
            Keys.onReturnPressed: view.applyCurrent()
            Keys.onEnterPressed: view.applyCurrent()
            Keys.onEscapePressed: { if (root.filter !== "") setFilter(""); else root.open = false; }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Backspace) { setFilter(root.filter.slice(0, -1)); event.accepted = true; return; }
                if (event.text.length === 1 && event.text >= " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                    setFilter(root.filter + event.text); event.accepted = true;
                }
            }
            function setFilter(f) { root.filter = f; view.moved = true; view.currentIndex = 0; }

            ColumnLayout {
                id: col
                width: parent.width
                spacing: 0

                PathView {
                    id: view
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Math.min(full.numItems, count) * root.itemWidth
                    Layout.preferredHeight: full.cardsHeight
                    model: root.shown
                    pathItemCount: full.numItems
                    cacheItemCount: 4
                    snapMode: PathView.SnapToItem
                    preferredHighlightBegin: 0.5
                    preferredHighlightEnd: 0.5
                    highlightRangeMode: PathView.StrictlyEnforceRange
                    highlightMoveDuration: 300

                    property bool moved: false

                    function applyCurrent() {
                        if (root.shown.length) root.commit(root.shown[currentIndex]);
                    }
                    function syncToCurrent() {
                        const i = root.shown.indexOf(root.st.wallpaper);
                        if (i >= 0 && root.filter === "" && !moved) currentIndex = i;
                    }
                    Component.onCompleted: syncToCurrent()
                    Connections {
                        target: root
                        function onStChanged() { view.syncToCurrent(); }
                    }
                    onCurrentIndexChanged: if (moved && root.shown.length) root.preview(root.shown[currentIndex])

                    path: Path {
                        startY: view.height / 2
                        PathAttribute { name: "z"; value: 0 }
                        PathLine { x: view.width / 2; relativeY: 0 }
                        PathAttribute { name: "z"; value: 1 }
                        PathLine { x: view.width; relativeY: 0 }
                    }

                    // dragging the carousel previews like the arrow keys
                    onDraggingChanged: if (dragging) moved = true

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: ev => full.wheelSteps(ev, full.step)
                    }

                    // previous / next buttons at the edges (shown while the mouse is over the switcher)
                    PC3.ToolButton {
                        z: 10
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        focusPolicy: Qt.NoFocus
                        visible: view.count > 1
                        opacity: hover.hovered ? 0.9 : 0
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                        icon.name: "go-previous"
                        icon.width: Kirigami.Units.iconSizes.medium; icon.height: Kirigami.Units.iconSizes.medium
                        onClicked: full.step(-1)
                        PC3.ToolTip { text: i18n("Previous (scroll, ←)") }
                    }
                    PC3.ToolButton {
                        z: 10
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        focusPolicy: Qt.NoFocus
                        visible: view.count > 1
                        opacity: hover.hovered ? 0.9 : 0
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                        icon.name: "go-next"
                        icon.width: Kirigami.Units.iconSizes.medium; icon.height: Kirigami.Units.iconSizes.medium
                        onClicked: full.step(1)
                        PC3.ToolTip { text: i18n("Next (scroll, →)") }
                    }

                    delegate: Item {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property bool isCurrent: PathView.isCurrentItem
                        readonly property bool isActive: modelData === root.st.wallpaper

                        width: root.wallWidth + root.pad * 2
                        height: img.height + 16
                        z: PathView.z ?? 0
                        scale: isCurrent ? 1 : (PathView.onPath ? 0.8 : 0)
                        opacity: PathView.onPath ? 1 : 0
                        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 200 } }

                        // Schatten unter der aktuellen Karte
                        RectangularShadow {
                            anchors.fill: img
                            radius: img.radius
                            blur: 24
                            spread: 2
                            offset.y: 4
                            color: Qt.rgba(0, 0, 0, 0.45)
                            opacity: card.isCurrent ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                        }

                        Rectangle {
                            id: img
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 8
                            width: root.wallWidth
                            height: width * 9 / 16
                            radius: 16
                            color: Kirigami.Theme.alternateBackgroundColor
                            clip: true

                            // abgerundetes Bild ohne teure Grafik-Maske
                            Kirigami.ShadowedImage {
                                id: pic
                                anchors.fill: parent
                                radius: img.radius
                                color: "transparent"
                                source: "file://" + (root.thumbs[card.modelData] || card.modelData)
                                sourceSize.width: 640
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                            Rectangle {
                                anchors.fill: parent
                                radius: img.radius
                                color: "transparent"
                                border.width: card.isActive ? 2 : 0
                                border.color: Kirigami.Theme.highlightColor
                            }
                            Rectangle {
                                anchors.fill: parent
                                radius: img.radius
                                color: Kirigami.Theme.textColor
                                opacity: ma.containsMouse && !card.isCurrent ? 0.08 : 0
                            }
                            // hover hint on the centered card: one click applies it
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 12
                                width: applyRow.implicitWidth + 24
                                height: 32
                                radius: 16
                                color: Kirigami.Theme.highlightColor
                                opacity: ma.containsMouse && card.isCurrent ? 0.95 : 0
                                visible: opacity > 0
                                Behavior on opacity { NumberAnimation { duration: 150 } }
                                Row {
                                    id: applyRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Kirigami.Icon {
                                        source: "dialog-ok-apply"
                                        width: Kirigami.Units.iconSizes.small; height: width
                                        color: Kirigami.Theme.highlightedTextColor
                                        isMask: true
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    PC3.Label {
                                        text: card.isActive ? i18n("Current wallpaper") : i18n("Click to apply")
                                        color: Kirigami.Theme.highlightedTextColor
                                        font.weight: Font.DemiBold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: ma
                            anchors.fill: img
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (card.isCurrent) view.applyCurrent();
                                else { view.moved = true; view.currentIndex = card.index; }
                            }
                            onDoubleClicked: root.commit(card.modelData)
                        }
                    }

                    PC3.Label {
                        anchors.centerIn: parent
                        visible: view.count === 0
                        text: root.st.wallpapers.length ? i18n("No wallpapers found") : i18n("Put some wallpapers in ~/Pictures/Wallpapers")
                        opacity: 0.7
                    }
                }

                // footer: search (only while typing) on the left, controls on the right
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    Layout.leftMargin: root.pad + 4
                    Layout.rightMargin: root.pad + 4
                    Layout.bottomMargin: 6
                    spacing: Kirigami.Units.smallSpacing + 2

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        // name of the centered wallpaper; typing searches
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.filter === ""
                            spacing: Kirigami.Units.largeSpacing
                            PC3.Label {
                                text: root.shown.length ? root.nice(root.shown[view.currentIndex] || "") : ""
                                font.weight: Font.DemiBold
                            }
                            PC3.Label { text: "\u2315  " + i18n("Type to search"); opacity: 0.7 }   // ≈ fgDim (secondary text, same contrast as elsewhere)
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.filter !== ""
                            height: 30; radius: 15
                            width: Math.min(parent.width, searchLabel.implicitWidth + 30)
                            color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.22)
                            border.width: 1; border.color: Kirigami.Theme.highlightColor
                            PC3.Label {
                                id: searchLabel
                                anchors.centerIn: parent
                                text: "\u2315  " + root.filter
                            }
                        }
                    }
                    PC3.BusyIndicator {
                        running: root.busy; visible: root.busy
                        implicitWidth: Kirigami.Units.iconSizes.smallMedium; implicitHeight: implicitWidth
                    }
                    Chip {
                        text: i18n("Colors from wallpaper")
                        tip: i18n("Off: the fixed Archipel palette, independent of the wallpaper")
                        checked: root.st.auto
                        enabled: !root.busy
                        onClicked: root.exec(root.cli + " auto " + (checked ? "off" : "on"))
                    }
                    // color style: ‹ name › – click the arrows or scroll
                    Rectangle {
                        id: stylePill
                        implicitHeight: 30
                        implicitWidth: styleRow.implicitWidth + 8
                        radius: 15
                        enabled: !root.busy && root.st.auto
                        opacity: enabled ? 1 : 0.4
                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.07)
                        readonly property int idx: root.pendingStyle >= 0 ? root.pendingStyle
                            : Math.max(0, (root.st.styles || []).findIndex(s => s.id === (root.st.style || "neon")))
                        Row {
                            id: styleRow
                            anchors.centerIn: parent
                            IconBtn { size: 26; anchors.verticalCenter: parent.verticalCenter; icon: "go-previous-symbolic"; onClicked: root.styleStep(-1) }
                            PC3.Label {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Kirigami.Units.gridUnit * 5.5
                                horizontalAlignment: Text.AlignHCenter
                                text: ((root.st.styles || [])[stylePill.idx] || {}).label || ""
                            }
                            IconBtn { size: 26; anchors.verticalCenter: parent.verticalCenter; icon: "go-next-symbolic"; onClicked: root.styleStep(1) }
                        }
                        HoverHandler { id: styleHover }
                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            enabled: stylePill.enabled
                            onWheel: ev => full.wheelSteps(ev, root.styleStep)
                        }
                        PC3.ToolTip { text: i18n("Color style (scroll here or ↑ ↓)"); visible: styleHover.hovered }
                    }
                    Chip {
                        text: i18n("Tint surfaces")
                        tip: i18n("On: backgrounds and panel take on a subtle tint of the wallpaper color (like Material You). Off: neutral dark grey or cream.")
                        checked: root.st.tint !== false
                        enabled: !root.busy && root.st.auto
                        onClicked: root.exec(root.cli + " tint " + (checked ? "off" : "on"))
                    }
                    Chip {
                        text: i18n("Light by day, dark at night")
                        tip: i18n("Follows sunrise and sunset at your weather location. Off: the wallpaper decides between light and dark.")
                        checked: root.st.daynight === true
                        enabled: !root.busy && root.st.auto
                        onClicked: root.exec(root.cli + " daynight " + (checked ? "off" : "on"))
                    }
                    Item { implicitWidth: 2 }
                    IconBtn {
                        icon: "configure-symbolic"
                        tip: i18n("Desktop widgets")
                        checked: root.showSettings
                        onClicked: root.showSettings = !root.showSettings
                    }
                    IconBtn {
                        icon: "document-open-folder-symbolic"
                        tip: i18n("Open wallpaper folder")
                        onClicked: root.exec("xdg-open " + root.q("@WALLDIR@"))
                    }
                    IconBtn {
                        icon: "window-close-symbolic"
                        tip: i18n("Close (Esc)")
                        onClicked: root.open = false
                    }
                }
                // second row (gear): desktop widgets and weather location
                RowLayout {
                    visible: root.showSettings
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    Layout.leftMargin: root.pad + 4
                    Layout.rightMargin: root.pad + 4
                    Layout.bottomMargin: 6
                    spacing: Kirigami.Units.smallSpacing + 2
                    Item { Layout.fillWidth: true }
                    PC3.Label { text: i18n("Desktop widgets:"); opacity: 0.7 }   // ≈ fgDim (secondary text, same contrast as elsewhere)
                    Repeater {
                        model: [{ id: "visualizer", label: i18n("Audio visualizer") },
                                { id: "sysinfo", label: i18n("System info") },
                                { id: "clock", label: i18n("Clock") }]
                        delegate: Chip {
                            required property var modelData
                            text: modelData.label
                            checked: !root.st.widgets || root.st.widgets[modelData.id] !== false
                            enabled: !root.busy
                            onClicked: root.exec(root.cli + " widget " + modelData.id + " " + (checked ? "off" : "on"))
                        }
                    }
                    Item { implicitWidth: Kirigami.Units.largeSpacing }
                    PC3.Label { text: i18n("Weather:"); opacity: 0.7 }   // ≈ fgDim (secondary text, same contrast as elsewhere)
                    PC3.TextField {
                        id: cityField
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 10
                        placeholderText: i18n("auto (your location)")
                        text: root.st.weather && root.st.weather !== "auto" ? root.st.weather : ""
                        onAccepted: root.exec(root.cli + " weather " + (text.trim() === "" ? "auto" : root.q(text.trim())))
                        PC3.ToolTip { text: i18n("Empty + Enter = automatic location, or type a city and press Enter") }
                    }
                }
            }
            Component.onCompleted: full.forceActiveFocus()
        }
    }
}

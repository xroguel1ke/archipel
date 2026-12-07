// Archipel – Plasma layout (run via org.kde.PlasmaShell.evaluateScript)
// Placeholders replaced by install.sh: @PRESETS@ @WANT_PANEL@ @WANT_DESKTOP@

var presets = "@PRESETS@";

if (@WANT_PANEL@) {
    // keep the pinned apps of the existing task manager
    var launchers = "";
    panels().forEach(function (p) {
        p.widgets().forEach(function (w) {
            if (launchers === "" && (w.type == "org.kde.plasma.icontasks" || w.type == "org.kde.plasma.taskmanager")) {
                w.currentConfigGroup = ["General"];
                launchers = String(w.readConfig("launchers", ""));
            }
        });
    });
    panels().forEach(function (p) { p.remove(); });

    var p = new Panel;
    p.location = "bottom";
    p.height = 46;
    p.floating = true;
    p.alignment = "center";
    p.lengthMode = "fill";

    // left island: launcher + media (weather takes the media slot while nothing plays)
    var k = p.addWidget("org.kde.plasma.kickoff");
    k.currentConfigGroup = ["Shortcuts"];
    k.writeConfig("global", "Alt+F1");
    var m = p.addWidget("plasmusic-toolbar");
    if (m) {
        m.currentConfigGroup = ["General"];
        m.writeConfig("maxSongWidthInPanel", 170);
        m.writeConfig("useAlbumCoverAsPanelIcon", true);
        m.writeConfig("albumCoverRadius", 6);
        m.writeConfig("showWhenNoMedia", false);
        m.writeConfig("noMediaText", "Nothing playing");
        // scroll the title only on mouse-over: constant scrolling costs ~15 % of a CPU core
        m.writeConfig("textScrollingBehaviour", 1);
        m.writeConfig("pauseTextScrollingWhileMediaIsNotPlaying", true);
    }
    p.addWidget("archipel.weather");
    p.addWidget("org.kde.plasma.panelspacer");

    // middle island: dock
    var t = p.addWidget("org.kde.plasma.icontasks");
    t.currentConfigGroup = ["General"];
    if (launchers !== "") t.writeConfig("launchers", launchers);
    t.writeConfig("iconSpacing", 2);
    p.addWidget("org.kde.plasma.panelspacer");

    // right island: wallpaper switcher, tray, clock
    var sw = p.addWidget("archipel.switcher");
    if (sw) { sw.currentConfigGroup = ["Shortcuts"]; sw.writeConfig("global", "Meta+Space"); }
    var tray = p.addWidget("org.kde.plasma.systemtray");
    if (tray) {
        // power profiles always visible (a desktop without battery hides it otherwise); brightness,
        // keyboard layout and the tray media player (the left island already has one) go behind the arrow
        tray.currentConfigGroup = ["General"];
        tray.writeConfig("shownItems", ["org.kde.plasma.battery"]);
        tray.writeConfig("hiddenItems", ["org.kde.plasma.brightness", "org.kde.plasma.keyboardlayout", "org.kde.plasma.mediacontroller"]);
    }
    var c = p.addWidget("org.kde.plasma.digitalclock");
    c.currentConfigGroup = ["Appearance"];
    c.writeConfig("showDate", false);
    c.writeConfig("autoFontAndSize", false);
    c.writeConfig("fontFamily", "Orbitron");
    c.writeConfig("fontWeight", 600);
    c.writeConfig("fontSize", 11);   // level with the tray icons

    // Panel Colorizer: islands normally, flat bar when a window is maximized
    var pc = p.addWidget("luisbocanegra.panel.colorizer");
    if (pc) {
        pc.currentConfigGroup = ["General"];
        pc.writeConfig("isEnabled", true);
        pc.writeConfig("hideWidget", true);
        pc.writeConfig("islandsEnabled", true);
        pc.writeConfig("islandSeparatorWidget", "org.kde.plasma.panelspacer");
        pc.writeConfig("animatePropertyChanges", true);
        pc.writeConfig("animationDuration", 75);    // islands <-> flat on maximize: snappier than the default
        pc.writeConfig("enableDBusService", true);
        pc.writeConfig("presetAutoloading", JSON.stringify({
            enabled: true, filterByScreen: true,
            normal: presets + "Archipel Islands",
            floating: presets + "Archipel Islands",
            maximized: presets + "Archipel Flat",
            fullscreenWindow: presets + "Archipel Flat"
        }));
    }
}

if (@WANT_DESKTOP@) {
    var d = desktops()[0];
    var g = screenGeometry(d.screen);
    d.widgets().forEach(function (w) {
        if (["org.kde.plasma.digitalclock", "org.kde.plasma.systemmonitor", "archipel.clock",
             "archipel.sysinfo", "luisbocanegra.audio.visualizer"].indexOf(w.type) >= 0) w.remove();
    });
    d.addWidget("archipel.sysinfo", 32, 32, 340, 112);
    d.addWidget("archipel.clock", Math.round(g.width / 2 - 300), 22, 600, 190);
    var vh = 388, vy = Math.round((g.height - 60) / 2 - vh / 2);
    ["left", "right"].forEach(function (side) {
        var v = d.addWidget("luisbocanegra.audio.visualizer", side == "left" ? 0 : g.width - 256, vy, 256, vh);
        if (!v) return;
        v.currentConfigGroup = ["General"];
        v.writeConfig("orientation", side == "left" ? 2 : 3);
        v.writeConfig("visualizerStyle", 2);
        v.writeConfig("barCount", 32);
        v.writeConfig("barWidth", 6);
        v.writeConfig("barGap", 6);
        v.writeConfig("blockHeight", 4);
        v.writeConfig("desktopWidgetBg", 0);
        v.writeConfig("hideWhenIdle", true);
        v.writeConfig("disableLeftClick", true);
        v.writeConfig("hideToolTip", true);
        v.writeConfig("pauseOnFullScreenWindow", true);
        v.writeConfig("pauseOnMaximizedWindow", true);
        v.writeConfig("framerate", 30);   // half the CPU of the default 60 fps
    });
}

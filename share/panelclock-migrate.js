// Archipel – swap the Archipel-styled KDE digital clock (Orbitron) for archipel.panelclock.
// KDE's clock turns its fixed font size into pixels via the physical pixel density, so it was tiny on
// large high-resolution screens. Clocks the user set up differently are left alone.
// The old clock only goes once the new one is in the panel, so a missing widget never leaves it without a clock.
// Also puts the clock back into Archipel panels that lost it that way (an earlier version removed it first).
if (knownWidgetTypes.indexOf("archipel.panelclock") >= 0) {
    panels().forEach(function (p) {
        var ws = p.widgets(), old = [], hasClock = false, archipel = false;
        ws.forEach(function (w) {
            if (w.type == "archipel.panelclock") hasClock = true;
            if (w.type == "archipel.switcher") archipel = true;
            if (w.type != "org.kde.plasma.digitalclock") return;
            w.currentConfigGroup = ["Appearance"];
            if (String(w.readConfig("fontFamily", "")) == "Orbitron") old.push(w); else hasClock = true;
        });
        if (hasClock || (!old.length && !archipel)) return;
        if (!p.addWidget("archipel.panelclock")) return;
        old.forEach(function (w) { w.remove(); });
    });
}

// Archipel – swap the Archipel-styled KDE digital clock (Orbitron) for archipel.panelclock.
// KDE's clock turns its fixed font size into pixels via the physical pixel density, so it was tiny on
// large high-resolution screens. Clocks the user set up differently are left alone.
panels().forEach(function (p) {
    p.widgets().forEach(function (w) {
        if (w.type != "org.kde.plasma.digitalclock") return;
        w.currentConfigGroup = ["Appearance"];
        if (String(w.readConfig("fontFamily", "")) != "Orbitron") return;
        w.remove();
        p.addWidget("archipel.panelclock");
    });
});

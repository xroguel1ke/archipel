// Kitty Neon: stop the desktop audio visualizers (Kurve) while windows cover them – no CPU for
// animations nobody can see. Positions are read from plasmashell, so moved widgets keep working.
var vizs = [];      // [{id, x, y, w, h}] in global coordinates
var state = {};     // id -> stopped?

function on(sig, fn) { if (sig && sig.connect) sig.connect(fn); }

function loadPositions() {
    var js = "var o=[]; desktops().forEach(function(d){ var g=screenGeometry(d.screen); d.widgets().forEach(function(w){" +
             " if (w.type=='luisbocanegra.audio.visualizer'){ var r=w.geometry;" +
             " o.push([w.id, g.x+r.x, g.y+r.y, r.width, r.height].join(',')); }}); }); print(o.join(';'));";
    callDBus("org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell", "evaluateScript", js, function (out) {
        vizs = [];
        String(out || "").split(";").forEach(function (s) {
            var a = s.split(",");
            if (a.length == 5) vizs.push({ id: a[0], x: +a[1], y: +a[2], w: +a[3], h: +a[4] });
        });
        state = {};
        update();
    });
}

function overlap(a, b) {
    var w = Math.min(a.x + a.w, b.x + b.width) - Math.max(a.x, b.x);
    var h = Math.min(a.y + a.h, b.y + b.height) - Math.max(a.y, b.y);
    return (w > 0 && h > 0) ? w * h : 0;
}

function covered(r) {
    if (workspace.showingDesktop) return false;
    var area = r.w * r.h, sum = 0;
    var ws = workspace.stackingOrder;
    for (var i = 0; i < ws.length; i++) {
        var w = ws[i];
        if (!w.normalWindow || w.minimized || w.hidden || !(w.onAllDesktops || w.desktops.indexOf(workspace.currentDesktop) >= 0)) continue;
        sum = Math.max(sum, overlap(r, w.frameGeometry));
    }
    return sum >= area * 0.7;   // at least 70 % hidden behind one window
}

function update() {
    var changes = [];
    vizs.forEach(function (v) {
        var c = covered(v);
        if (state[v.id] !== c) { state[v.id] = c; changes.push(v.id + ":" + c); }
    });
    if (!changes.length) return;
    var js = "var m={" + changes.join(",") + "}; desktops().forEach(function(d){ d.widgets().forEach(function(w){" +
             " if (w.id in m){ w.currentConfigGroup=['General']; w.writeConfig('_stopCava', m[w.id]); }}); });";
    callDBus("org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell", "evaluateScript", js);
}

function watch(w) {
    on(w.frameGeometryChanged, update);
    on(w.minimizedChanged, update);
    on(w.desktopsChanged, update);
}

workspace.windowList().forEach(watch);
on(workspace.windowAdded, function (w) { watch(w); loadPositions(); });
on(workspace.windowRemoved, update);
on(workspace.currentDesktopChanged, update);
on(workspace.showingDesktopChanged, update);
on(workspace.windowActivated, update);
on(workspace.screensChanged, loadPositions);
loadPositions();

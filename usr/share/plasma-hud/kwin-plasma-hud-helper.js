// KWin 6 helper for plasma-hud: reports the active window's client-area geometry
// (below the titlebar) and its output, so the daemon can anchor rofi's layer-shell
// surface at the window's top-left corner.
var last = null;

function isHud(w) {
    return w && String(w.resourceClass).toLowerCase() === "rofi";
}

function push() {
    var w = last;
    if (!w || w.deleted) return;
    var g = w.clientGeometry, o = w.output, og = o ? o.geometry : null;
    callDBus("com.github.zren.PlasmaHUD", "/PlasmaHUD", "com.github.zren.PlasmaHUD",
             "setWindowGeometryJson", JSON.stringify({
                 x: g.x, y: g.y, width: g.width, height: g.height,
                 output: o ? o.name : "",
                 outputX: og ? og.x : 0, outputY: og ? og.y : 0
             }));
}

function track(w) {
    if (!w || isHud(w) || !w.normalWindow) return;
    if (last) {
        try { last.frameGeometryChanged.disconnect(push); } catch (e) {}
        try { last.outputChanged.disconnect(push); } catch (e) {}
    }
    last = w;
    w.frameGeometryChanged.connect(push);
    w.outputChanged.connect(push);
    push();
}

workspace.windowActivated.connect(track);
track(workspace.activeWindow);

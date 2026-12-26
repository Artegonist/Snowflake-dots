.pragma library

var shellNamespaces = /^(quickshell|snowflake|player-module)/
var overlays = /^(quickshell:osd|snowflake-welcome)$/
var terminals = /^kitty/i

function zone(x, y, w, h, snow) {
    return { x: x, y: y, w: w, h: h, snow: snow }
}

function panelOpen(p) {
    if (p.expanded !== undefined)
        return p.expanded
    if (p.menuVisible !== undefined)
        return p.menuVisible
    if (p.shown !== undefined)
        return p.shown
    return p.active === true
}

function panelZone(p, monitorW, monitorH, reserved, ignoreMode) {
    var r = p.exclusionMode === ignoreMode ? [0, 0, 0, 0] : reserved
    var left = r[0], top = r[1], right = r[2], bottom = r[3]
    var w = p.width, h = p.height
    var x = (monitorW - w) / 2
    var y = (monitorH - h) / 2
    if (p.anchors.left)
        x = left + p.margins.left
    else if (p.anchors.right)
        x = monitorW - right - p.margins.right - w
    if (p.anchors.top)
        y = top + p.margins.top
    else if (p.anchors.bottom)
        y = monitorH - bottom - p.margins.bottom - h
    return zone(x, y, w, h, true)
}

function windowZones(monitor, clients, layers) {
    var workspace = monitor.activeWorkspace.id
    var special = monitor.specialWorkspace ? monitor.specialWorkspace.id : 0
    var shown = clients.filter(function(c) {
        if (!c.mapped || c.hidden)
            return false
        if (c.pinned)
            return c.monitor === monitor.id
        return c.workspace.id === workspace || (special !== 0 && c.workspace.id === special)
    })

    function rank(c) {
        var value = 0
        if (special !== 0 && c.workspace.id === special)
            value += 4
        if (c.fullscreen)
            value += 2
        if (c.floating)
            value += 1
        return value
    }

    shown.sort(function(a, b) {
        return rank(b) - rank(a) || a.focusHistoryID - b.focusHistoryID
    })

    var covered = shown.some(function(c) { return c.fullscreen === 2 || c.fullscreen === true })
    var result = []
    var levels = (layers[monitor.name] || {}).levels || {}
    var order = covered ? ["3"] : ["3", "2"]

    ;(levels["3"] || []).forEach(function(layer) {
        if (overlays.test(layer.namespace))
            result.push(zone(layer.x - monitor.x, layer.y - monitor.y, layer.w, layer.h, true))
    })

    order.forEach(function(level) {
        (levels[level] || []).forEach(function(layer) {
            if (!shellNamespaces.test(layer.namespace))
                result.push(zone(layer.x - monitor.x, layer.y - monitor.y, layer.w, layer.h, false))
        })
    })

    shown.forEach(function(c) {
        result.push(zone(c.at[0] - monitor.x, c.at[1] - monitor.y, c.size[0], c.size[1], terminals.test(c["class"])))
    })

    if (shown.some(function(c) { return !!c.fullscreen }))
        result.push(zone(-100000, -100000, 200000, 200000, false))

    return { zones: result, covered: covered, reserved: monitor.reserved || [0, 0, 0, 0] }
}

function fits(zones, x, y, w, h, width, height) {
    var cx = Math.max(0, Math.min(width - 1, x + w / 2))
    var top = Math.max(0, Math.min(height - 1, y))
    var bottom = Math.max(0, Math.min(height - 1, y + h - 1))
    return snows(zones, cx, top) && snows(zones, cx, bottom)
}

function snows(zones, x, y) {
    for (var i = 0; i < zones.length; i++) {
        var z = zones[i]
        if (x >= z.x && x < z.x + z.w && y >= z.y && y < z.y + z.h)
            return z.snow
    }
    return true
}

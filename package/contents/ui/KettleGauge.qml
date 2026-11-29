/*
 * Kettle-shaped temperature display.
 *   - the water level rises with the temperature (0 °C empty … 100 °C full)
 *   - the water colour runs from blue (cold) through amber to red (boiling)
 *   - a dashed line marks the target temperature (hover it to read it)
 *   - bubbles, and steam from the spout, animate while heating
 *
 * The drawing uses a fixed design grid (kettle from x 9–91, y 22.5–98) that is
 * scaled to fit the item and centred, so the margins are even on every side.
 * SPDX-FileCopyrightText: 2026 Tony Ayre <me@tonyayre.net>
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

Item {
    id: gauge

    property var value              // current temperature (number or undefined)
    property var target             // target temperature (number or undefined)
    property real minValue: 0
    property real maxValue: 100
    property bool active: false     // heating
    property bool warm: false       // keeping warm
    property bool offline: false
    property string unit: "°C"

    // ---- interaction: the body (temperature), handle, base and lid are buttons
    property bool interactive: false
    property bool canKeepWarm: false
    property bool lidEnabled: false      // the lid opens the settings
    property string handleTip: ""
    property string hoverPart: ""        // "body", "target", "handle", "base", "lid" or ""
    signal temperatureClicked()
    signal handleClicked()
    signal baseClicked()
    signal lidClicked()
    onHoverPartChanged: canvas.requestPaint()

    // ---- design grid → item coordinates
    readonly property real vx0: 9
    readonly property real vy0: 22.5
    readonly property real vw: 82
    readonly property real vh: 75.5
    readonly property real sc: Math.max(0.0001, Math.min(width / vw, height / vh))
    readonly property real ox: (width - vw * sc) / 2
    readonly property real oy: (height - vh * sc) / 2
    function px(x) { return ox + (x - vx0) * sc }
    function py(y) { return oy + (y - vy0) * sc }

    implicitWidth: Kirigami.Units.gridUnit * 12
    implicitHeight: implicitWidth * vh / vw

    readonly property bool hasValue: value !== undefined && value !== null && !isNaN(Number(value))
    readonly property bool hasTarget: target !== undefined && target !== null && !isNaN(Number(target))

    function frac(v) { return Math.max(0, Math.min(1, (Number(v) - minValue) / (maxValue - minValue))) }
    // water surface / target line height in the design grid (body inside runs 38–89)
    function levelY(t) { return 89 - frac(t) * (89 - 38) }

    // cold blue → pale (lukewarm) → peach → amber → orange → red
    readonly property var stops: [
        [0, "#2e86de"], [25, "#48b5e6"], [42, "#bfe3f2"], [52, "#f9d29b"],
        [65, "#f6a623"], [85, "#f0703c"], [100, "#da4453"]
    ]
    function waterColor(t) {
        t = Math.max(stops[0][0], Math.min(stops[stops.length - 1][0], t))
        for (let i = 1; i < stops.length; ++i) {
            if (t <= stops[i][0]) {
                const a = Qt.color(stops[i - 1][1]), b = Qt.color(stops[i][1])
                const k = (t - stops[i - 1][0]) / (stops[i][0] - stops[i - 1][0])
                return Qt.rgba(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k, 1)
            }
        }
        return Qt.color(stops[stops.length - 1][1])
    }

    // animated display value, so the water rises smoothly
    property real shown: hasValue ? Number(value) : minValue
    Behavior on shown { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }

    // animation clock: only runs while heating and on screen
    property real phase: 0
    NumberAnimation on phase {
        running: gauge.active && !gauge.offline && gauge.visible
        from: 0; to: 1000; duration: 1000000
        loops: Animation.Infinite
    }

    onShownChanged: canvas.requestPaint()
    onTargetChanged: canvas.requestPaint()
    onOfflineChanged: canvas.requestPaint()
    onActiveChanged: canvas.requestPaint()
    onWarmChanged: canvas.requestPaint()
    onPhaseChanged: canvas.requestPaint()
    onScChanged: canvas.requestPaint()

    // pale (lukewarm) water needs dark text, deeper colours need white
    readonly property bool lightWater: {
        const c = waterColor(shown)
        return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b > 0.62
    }
    readonly property color overWaterInk: lightWater ? "#232629" : "white"

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true
        renderStrategy: Canvas.Cooperative
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function bodyPath(ctx) {
            ctx.beginPath()
            ctx.moveTo(31, 35)
            ctx.lineTo(69, 35)
            ctx.lineTo(75.5, 83)
            ctx.quadraticCurveTo(76.2, 89, 70, 89)
            ctx.lineTo(30, 89)
            ctx.quadraticCurveTo(23.8, 89, 24.5, 83)
            ctx.closePath()
        }
        function roundRect(ctx, x, y, w, h, r) {
            ctx.beginPath()
            ctx.moveTo(x + r, y)
            ctx.lineTo(x + w - r, y); ctx.quadraticCurveTo(x + w, y, x + w, y + r)
            ctx.lineTo(x + w, y + h - r); ctx.quadraticCurveTo(x + w, y + h, x + w - r, y + h)
            ctx.lineTo(x + r, y + h); ctx.quadraticCurveTo(x, y + h, x, y + h - r)
            ctx.lineTo(x, y + r); ctx.quadraticCurveTo(x, y, x + r, y)
            ctx.closePath()
        }

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.translate(gauge.ox, gauge.oy)
            ctx.scale(gauge.sc, gauge.sc)
            ctx.translate(-gauge.vx0, -gauge.vy0)

            const tc = Kirigami.Theme.textColor
            const hl = Kirigami.Theme.highlightColor
            const ink = gauge.offline ? Kirigami.Theme.disabledTextColor : tc
            const inkA = (a) => Qt.rgba(ink.r, ink.g, ink.b, a)
            const ph = gauge.phase

            // ---- steam from the spout (while heating, or when the water is very hot)
            if (!gauge.offline && gauge.hasValue && (gauge.active || gauge.shown >= 80)) {
                ctx.lineWidth = 2
                ctx.lineCap = "round"
                for (let i = 0; i < 3; ++i) {
                    const x0 = 12.5 + i * 4.5
                    const drift = gauge.active ? Math.sin(ph * 3 + i * 2) * 1.2 : 0
                    const alpha = gauge.active ? 0.25 + 0.2 * (0.5 + 0.5 * Math.sin(ph * 4 + i * 1.7)) : 0.25
                    ctx.strokeStyle = inkA(alpha)
                    ctx.beginPath()
                    ctx.moveTo(x0, 38.5 - i)
                    ctx.bezierCurveTo(x0 - 2.5 + drift, 34 - i, x0 + 2.5 + drift, 30 - i, x0 + drift, 25.5 - i * 0.5)
                    ctx.stroke()
                }
            }

            // ---- handle and spout (behind the body)
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.strokeStyle = gauge.hoverPart === "handle" ? hl : inkA(0.8)
            ctx.lineWidth = gauge.hoverPart === "handle" ? 6 : 5
            ctx.beginPath()
            ctx.moveTo(70.5, 41); ctx.lineTo(80, 41)
            ctx.quadraticCurveTo(87, 41, 87, 48)
            ctx.lineTo(87, 66)
            ctx.quadraticCurveTo(87, 73, 80, 73)
            ctx.lineTo(75.5, 73)
            ctx.stroke()
            ctx.strokeStyle = inkA(0.8)
            ctx.lineWidth = 6
            ctx.beginPath()
            ctx.moveTo(28, 54); ctx.lineTo(14, 43)
            ctx.stroke()

            // ---- glass body background
            bodyPath(ctx)
            ctx.fillStyle = inkA(0.07)
            ctx.fill()

            // ---- water, clipped to the body
            if (!gauge.offline && gauge.hasValue) {
                const bottom = 89
                const f = gauge.frac(gauge.shown)
                const level = gauge.levelY(gauge.shown)
                const col = gauge.waterColor(gauge.shown)
                ctx.save()
                bodyPath(ctx)
                ctx.clip()

                const amp = gauge.active ? 1.4 : 0.6
                ctx.beginPath()
                ctx.moveTo(20, bottom + 2)
                for (let x = 20; x <= 80; x += 2)
                    ctx.lineTo(x, level + Math.sin(x * 0.18 + ph * 6) * amp)
                ctx.lineTo(80, bottom + 2)
                ctx.closePath()
                const grad = ctx.createLinearGradient(0, level, 0, bottom)
                grad.addColorStop(0, Qt.rgba(Math.min(1, col.r + 0.12), Math.min(1, col.g + 0.12), Math.min(1, col.b + 0.12), 0.95))
                grad.addColorStop(1, Qt.rgba(col.r * 0.8, col.g * 0.8, col.b * 0.8, 1))
                ctx.fillStyle = grad
                ctx.fill()

                // bubbles while heating
                if (gauge.active && f > 0.05) {
                    ctx.fillStyle = Qt.rgba(1, 1, 1, 0.55)
                    const xs = [34, 42, 51, 58, 65, 46]
                    for (let i = 0; i < xs.length; ++i) {
                        const span = bottom - level - 3
                        if (span <= 2) break
                        const y = bottom - 2 - ((ph * (9 + i * 2.3) + i * 13) % span)
                        const r = 0.8 + (i % 3) * 0.45
                        ctx.beginPath()
                        ctx.arc(xs[i] + Math.sin(ph * 5 + i) * 0.8, y, r, 0, Math.PI * 2)
                        ctx.fill()
                    }
                }
                ctx.restore()
            }

            // ---- target marker (dashed); highlighted while hovered
            if (!gauge.offline && gauge.hasTarget) {
                const ty = gauge.levelY(gauge.target)
                const hovered = gauge.hoverPart === "target"
                ctx.save()
                bodyPath(ctx)
                ctx.clip()
                const lineUnderWater = gauge.hasValue && Number(gauge.target) <= gauge.shown
                ctx.strokeStyle = hovered ? hl
                               : lineUnderWater ? Qt.rgba(gauge.overWaterInk.r, gauge.overWaterInk.g, gauge.overWaterInk.b, 0.7)
                               : inkA(0.6)
                ctx.lineWidth = hovered ? 1.8 : 1.1
                ctx.lineCap = "butt"
                for (let x = 25; x < 76; x += 4.5) {
                    ctx.beginPath(); ctx.moveTo(x, ty); ctx.lineTo(x + 2.5, ty); ctx.stroke()
                }
                ctx.restore()
            }

            // ---- outline, lid, knob and base on top
            bodyPath(ctx)
            ctx.strokeStyle = gauge.hoverPart === "body" ? hl : inkA(0.85)
            ctx.lineWidth = gauge.hoverPart === "body" ? 3 : 2.4
            ctx.stroke()
            ctx.fillStyle = gauge.hoverPart === "lid" ? hl : inkA(0.85)
            roundRect(ctx, 28, 29.5, 44, 6, 3); ctx.fill()
            roundRect(ctx, 44, 24, 12, 6.5, 2.5); ctx.fill()
            ctx.fillStyle = gauge.hoverPart === "base" ? hl : inkA(0.85)
            roundRect(ctx, 18, 92, 64, 4.5, 2.2); ctx.fill()
            // power light: red while heating, amber while keeping warm
            if (!gauge.offline && (gauge.active || gauge.warm)) {
                ctx.fillStyle = gauge.active ? "#da4453" : "#f6a623"
                ctx.beginPath(); ctx.arc(50, 94.2, 1.4, 0, Math.PI * 2); ctx.fill()
            }
        }
    }

    // ---- temperature (or "Offline") inside the kettle body.
    // Drawn twice and clipped at the waterline, so the part above the water
    // uses the theme colour and the part under the water contrasts with it.
    readonly property string bigText: offline ? i18n("Offline") : hasValue ? Math.round(shown) + "°" : "–"
    readonly property real waterY: (offline || !hasValue) ? height : py(levelY(shown))
    readonly property real textCx: px(50)
    readonly property real textCy: py(62)

    component BigNumber: PlasmaComponents3.Label {
        text: gauge.bigText
        font.pixelSize: Math.max(1, gauge.sc * (gauge.offline ? 8.5 : 16))
        font.weight: gauge.offline ? Font.Normal : Font.DemiBold
        font.features: { "tnum": 1 }
    }

    Item {  // above the water
        x: 0; y: 0
        width: gauge.width
        height: Math.max(0, gauge.waterY)
        clip: true
        BigNumber {
            x: gauge.textCx - width / 2
            y: gauge.textCy - height / 2
            color: gauge.offline ? Kirigami.Theme.disabledTextColor : Kirigami.Theme.textColor
        }
    }
    Item {  // under the water
        x: 0; y: gauge.waterY
        width: gauge.width
        height: Math.max(0, gauge.height - gauge.waterY)
        clip: true
        visible: !gauge.offline && gauge.hasValue
        BigNumber {
            x: gauge.textCx - width / 2
            y: gauge.textCy - height / 2 - gauge.waterY
            color: gauge.overWaterInk
            style: gauge.lightWater ? Text.Normal : Text.Raised
            styleColor: Qt.rgba(0, 0, 0, 0.35)
        }
    }

    // ---- hit areas, positioned on the design grid
    component Hotspot: MouseArea {
        required property string part
        required property string tip
        property real gx; property real gy; property real gw; property real gh
        x: gauge.px(gx); y: gauge.py(gy)
        width: gw * gauge.sc; height: gh * gauge.sc
        visible: part === "lid" ? gauge.lidEnabled : (gauge.interactive && !gauge.offline)
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onContainsMouseChanged: {
            if (containsMouse && enabled) gauge.hoverPart = part
            else if (gauge.hoverPart === part) gauge.hoverPart = ""
        }
        PlasmaComponents3.ToolTip.text: tip
        PlasmaComponents3.ToolTip.visible: containsMouse && tip !== ""
        PlasmaComponents3.ToolTip.delay: part === "target" ? 0 : Kirigami.Units.toolTipDelay
    }
    Hotspot {
        part: "body"; tip: i18n("Change the temperature")
        gx: 25; gy: 36; gw: 50; gh: 53
        onClicked: gauge.temperatureClicked()
    }
    Hotspot {   // a thin band on the dashed line; declared after the body so it wins
        part: "target"
        tip: gauge.hasTarget ? i18n("Target: %1", Math.round(Number(gauge.target)) + gauge.unit) : ""
        visible: gauge.hasTarget && gauge.interactive && !gauge.offline
        gx: 25; gw: 50; gh: 6
        gy: gauge.levelY(gauge.hasTarget ? gauge.target : 0) - 3
        onClicked: gauge.temperatureClicked()
    }
    Hotspot {
        part: "handle"; tip: gauge.handleTip
        gx: 72; gy: 37; gw: 19; gh: 41
        onClicked: gauge.handleClicked()
    }
    Hotspot {
        part: "lid"; tip: i18n("Settings")
        gx: 27; gy: 22.5; gw: 46; gh: 13
        onClicked: gauge.lidClicked()
    }
    Hotspot {
        part: "base"
        tip: gauge.canKeepWarm ? i18n("Keep warm") : i18n("This kettle has no keep-warm setting")
        enabled: gauge.canKeepWarm
        gx: 15; gy: 89.5; gw: 70; gh: 8.5
        onClicked: gauge.baseClicked()
    }
}

/*
 * MyKettle - KDE Plasma 6 widget for Tuya / SETTI+ smart kettles.
 * Talks to the local "mykettle" backend service on 127.0.0.1.
 * SPDX-FileCopyrightText: 2026 Tony Ayre <me@tonyayre.net>
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import QtQuick
import QtQuick.Layouts
import QtCore
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    // ---------------------------------------------------------------- state
    property bool daemonUp: false
    property bool daemonChecked: false
    property bool backendInstalled: true
    property var st: null                    // last /api/status reply
    property string lastError: ""
    property bool busy: false
    property real userStoppedAt: 0

    readonly property bool configured: !!(st && st.configured)
    readonly property bool connected: !!(st && st.connected)
    readonly property var roles: st && st.roles ? st.roles : ({})
    readonly property string kettleName: st && st.name ? st.name : i18n("Kettle")
    // While offline the backend still holds the kettle's last values, so only
    // trust them when connected (otherwise reconnecting after the kettle was
    // unplugged mid-heat would look like "heating finished").
    readonly property bool heating: connected && val("power") === true
    // keep-warm is on if its switch is on, or the kettle reports a "warm" status
    readonly property bool keepingWarm: connected && (val("keep_warm") === true || String(val("status")) === "warm")
    // the kettle can keep water warm if any keep-warm setting is mapped
    readonly property bool canKeepWarm: has("keep_warm") || has("warm_time") || has("keep_warm_temp")
    readonly property var tempNow: val("temp_current")
    readonly property var tempTarget: val("temp_set")
    readonly property string unit: (has("temp_current") && roles.temp_current.unit) ? roles.temp_current.unit
                                 : (has("temp_set") && roles.temp_set.unit) ? roles.temp_set.unit : "°C"
    readonly property bool ready: daemonUp && configured
    readonly property string scriptPath: '"$HOME/.local/bin/mykettle"'
    readonly property string baseUrl: "http://127.0.0.1:" + Plasmoid.configuration.port

    function has(role) { return !!(roles && roles[role]) }
    function val(role) { return has(role) ? roles[role].value : undefined }
    function fmtTemp(t) {
        if (t === undefined || t === null || t === "") return "–"
        const n = Number(t)
        return isNaN(n) ? String(t) : (Math.round(n) + "°")
    }
    // plain-language names for common Tuya kettle states
    function friendlyStatus(s) {
        const names = {
            "standby": i18n("Ready"), "idle": i18n("Ready"), "free": i18n("Ready"),
            "heating": i18n("Heating"), "boiling": i18n("Boiling"),
            "cooling": i18n("Cooling down"), "warm": i18n("Keeping warm"), "keep_warm": i18n("Keeping warm"),
            "done": i18n("Ready"), "finish": i18n("Ready")
        }
        const k = String(s).toLowerCase()
        return names[k] !== undefined ? names[k] : humanize(s)
    }
    // "90 min" -> "1 h 30 min"
    function fmtMinutes(m) {
        m = Math.round(Number(m) || 0)
        if (m < 60) return i18n("%1 min", m)
        const h = Math.floor(m / 60), r = m % 60
        return r ? i18n("%1 h %2 min", h, r) : i18n("%1 h", h)
    }
    function humanize(s) {
        if (s === undefined || s === null) return ""
        s = String(s).replace(/_/g, " ")
        return s.charAt(0).toUpperCase() + s.slice(1)
    }

    readonly property string statusText: {
        if (!daemonChecked) return i18n("Connecting…")
        if (!backendInstalled) return i18n("Backend not installed")
        if (!daemonUp) return i18n("Background service is not running")
        if (!configured) return i18n("Setup required")
        if (!connected) return i18n("Offline")
        if (heating) {
            return has("temp_set") && tempTarget !== undefined
                ? i18n("Heating to %1", fmtTemp(tempTarget) + unit.replace("°", ""))
                : i18n("Heating")
        }
        if (keepingWarm) {
            return has("keep_warm_temp") ? i18n("Keeping warm at %1", fmtTemp(val("keep_warm_temp")) + unit.replace("°", ""))
                                         : i18n("Keeping warm")
        }
        if (has("status") && val("status") !== undefined) return friendlyStatus(val("status"))
        return i18n("Ready")
    }

    // ------------------------------------------------------- plasmoid setup
    Plasmoid.icon: "mykettle"
    Plasmoid.title: kettleName
    Plasmoid.status: (heating || keepingWarm || !ready) ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus
    toolTipMainText: kettleName
    toolTipSubText: {
        let s = statusText
        if (ready && daemonUp && !connected) s = i18n("Offline – reconnects automatically when the kettle is plugged in")
        if (ready && connected && tempNow !== undefined) s = i18n("Water: %1", fmtTemp(tempNow) + unit.replace("°", "")) + "\n" + s
        if (ready && connected && Plasmoid.configuration.middleClickToggles)
            s += "\n" + (heating ? i18n("Middle-click to stop") : i18n("Middle-click to start"))
        return s
    }
    switchWidth: Kirigami.Units.gridUnit * 12
    switchHeight: Kirigami.Units.gridUnit * 12

    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: root.heating ? i18n("Stop heating") : i18n("Start heating")
            icon.name: root.heating ? "media-playback-stop" : "media-playback-start"
            enabled: root.ready && root.connected
            onTriggered: root.togglePower()
        },
        PlasmaCore.Action {
            text: i18n("Run Setup Wizard…")
            icon.name: "tools-wizard"
            onTriggered: root.runSetup()
        },
        PlasmaCore.Action {
            text: i18n("Restart Backend Service")
            icon.name: "view-refresh"
            onTriggered: root.restartService()
        },
        PlasmaCore.Action {
            text: i18n("Open Setup Guide")
            icon.name: "help-contents"
            onTriggered: root.openGuide()
        }
    ]

    // ------------------------------------------------------------ backend API
    function api(method, path, body, cb) {
        const xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            let data = null
            try { data = JSON.parse(xhr.responseText) } catch (e) { }
            if (cb) cb(xhr.status, data)
        }
        xhr.open(method, baseUrl + path)
        if (method === "POST") {
            xhr.setRequestHeader("X-MyKettle-Token", apiToken)
            xhr.setRequestHeader("Content-Type", "application/json")
        }
        xhr.send(body ? JSON.stringify(body) : null)
    }

    function refresh() {
        api("GET", "/api/status", null, function (code, data) {
            daemonChecked = true
            if (code === 200 && data) {
                daemonUp = true
                backendInstalled = true
                // only count heating the kettle itself confirmed: a start it ignored
                // must not turn into "your water is ready" when it expires
                const wasHeating = heating && !(roles.power && roles.power.pending)
                st = data
                checkReady(wasHeating)
            } else {
                daemonUp = false
                checkBackend()
            }
        })
    }

    // The backend only accepts writes carrying the token from this file, which
    // only this user account can read.
    property string apiToken: ""
    function loadToken(cb) {
        exec.run('cat "${XDG_CONFIG_HOME:-$HOME/.config}/mykettle/api-token" 2>/dev/null', function (code, out) {
            apiToken = out.trim()
            if (cb) cb()
        })
    }
    Component.onCompleted: loadToken()

    function setValues(values, retried) {
        busy = true
        lastError = ""
        api("POST", "/api/set", { values: values }, function (code, data) {
            if (code === 403 && data && data.error === "bad token" && !retried) {
                // token missing or regenerated: read it again and retry once
                loadToken(function () { setValues(values, true) })
                return
            }
            busy = false
            if (code === 403 && data && data.error === "bad token") {
                lastError = i18n("The widget can't read the backend's access token. Restart the background service (right-click → Restart Backend Service).")
            } else if (code !== 200 || !data || !data.ok) {
                lastError = data && data.error ? data.error : i18n("Backend did not answer")
            }
            quickRefresh.restart()
        })
    }

    function setRole(role, value) {
        const v = {}
        v[role] = value
        setValues(v)
    }

    // value suitable for an Integer or Enum temperature role
    function tempValueFor(role, t) {
        const r = roles[role]
        if (!r || r.type !== "Enum") return Number(t)
        const range = r.range || []
        const s = String(t)
        if (range.indexOf(s) >= 0) return s
        for (let i = 0; i < range.length; ++i) {
            if (String(range[i]).match(/\d+/) && String(range[i]).match(/\d+/)[0] === s) return range[i]
        }
        return s
    }

    function startHeating(t) {
        const v = {}
        if (t !== undefined && t !== null && has("temp_set")) v.temp_set = tempValueFor("temp_set", t)
        v.power = true
        setValues(v)
    }
    function stopHeating() {
        userStoppedAt = Date.now()
        setValues({ power: false })
    }
    function togglePower() {
        if (!ready || !connected) return
        if (heating) stopHeating()
        else requestStart(tempTarget)
    }

    // Every start from the UI goes through here, so the optional
    // "Is there water in the kettle?" check can't be bypassed (middle-click,
    // context menu, handle, temperature picker). The question lives in the
    // popup, so open it if it is closed.
    property bool waterCheckPending: false
    property var waterCheckTemp
    function requestStart(t) {
        if (Plasmoid.configuration.confirmStart) {
            waterCheckTemp = t
            waterCheckPending = true
            expanded = true
        } else {
            startHeating(t)
        }
    }

    // "water is ready" notification
    function checkReady(wasHeating) {
        if (!Plasmoid.configuration.notifyReady || !connected) return
        if (wasHeating && !heating && Date.now() - userStoppedAt > 15000) {
            const t = tempNow !== undefined ? fmtTemp(tempNow) + unit.replace("°", "") : ""
            notify(i18n("Your water is ready"), t ? i18n("%1 is at %2", kettleName, t) : kettleName)
        }
    }

    // ------------------------------------------------------ shell commands
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        property var callbacks: ({})
        onNewData: (sourceName, data) => {
            const cb = callbacks[sourceName]
            delete callbacks[sourceName]
            disconnectSource(sourceName)
            if (cb) cb(data["exit code"], data["stdout"] || "", data["stderr"] || "")
        }
        function run(cmd, cb) {
            // a unique suffix lets the same command run again while one is still open
            const id = cmd + " #" + Date.now() + Math.random()
            callbacks[id] = cb
            connectSource(id)
        }
    }

    function shQuote(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }

    function checkBackend() {
        exec.run("test -x " + scriptPath + " && echo yes || echo no", function (code, out) {
            backendInstalled = out.trim() === "yes"
        })
    }
    function runSetup() {
        const m = scriptPath
        exec.run("export MYKETTLE_FROM_WIDGET=1; " +
                 "if command -v konsole >/dev/null; then konsole --hide-menubar -p tabtitle=MyKettle -e " + m + " setup; " +
                 "elif command -v kgx >/dev/null; then kgx -- " + m + " setup; " +
                 "elif command -v gnome-terminal >/dev/null; then gnome-terminal -- " + m + " setup; " +
                 "else xterm -e " + m + " setup; fi", function () { refresh() })
    }
    function startService() {
        exec.run("systemctl --user enable --now mykettle.service", function () { quickRefresh.restart() })
    }
    function restartService() {
        exec.run("systemctl --user restart mykettle.service", function () { quickRefresh.restart() })
    }
    function openGuide() {
        Qt.openUrlExternally(StandardPaths.writableLocation(StandardPaths.GenericDataLocation) + "/mykettle/docs/SETUP.md")
    }
    function notify(title, body) {
        const t = shQuote(title), b = shQuote(body)
        exec.run("notify-send -a MyKettle -i mykettle " + t + " " + b + " || " +
                 "gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications " +
                 "--method org.freedesktop.Notifications.Notify MyKettle 0 mykettle " + t + " " + b + " '[]' '{}' 8000", null)
    }

    // --------------------------------------------------------------- timers
    Timer {
        id: poll
        interval: root.expanded || root.heating ? 1500 : Math.max(2, Plasmoid.configuration.pollSeconds) * 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    Timer {
        id: quickRefresh
        interval: 400
        onTriggered: root.refresh()
    }
    onExpandedChanged: {
        if (root.expanded) root.refresh()
        else waterCheckPending = false   // closing the popup cancels an unanswered water check
    }
}

/*
 * Popup: setup guide when not configured, otherwise the kettle controls.
 *
 * The kettle drawing is the main control:
 *   - tap the temperature  -> temperature picker (quick picks, slider, Start)
 *   - tap the handle       -> start at the set temperature / stop
 *   - tap the base plate   -> keep-warm picker
 * SPDX-FileCopyrightText: 2026 Tony Ayre <me@tonyayre.net>
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: full

    // default size follows the kettle's own shape (82 × 75.5), so the margin is even all round
    readonly property real pad: Kirigami.Units.largeSpacing
    Layout.minimumWidth: Kirigami.Units.gridUnit * 10
    Layout.minimumHeight: (Layout.minimumWidth - pad * 2) * 75.5 / 82 + pad * 2
    Layout.preferredWidth: Kirigami.Units.gridUnit * 15
    Layout.preferredHeight: (Layout.preferredWidth - pad * 2) * 75.5 / 82 + pad * 2
    collapseMarginsHint: true

    function num(v) {
        if (v === undefined || v === null) return undefined
        const n = Number(v)
        if (!isNaN(n)) return n
        const m = String(v).match(/\d+/)
        return m ? Number(m[0]) : undefined
    }
    readonly property string degUnit: root.unit.replace("°", "")
    function tempLabel(t) { return root.fmtTemp(num(t)) + degUnit }


    contentItem: Loader {
        sourceComponent: root.ready ? controls : setup
    }

    // ------------------------------------------------------------- setup
    Component {
        id: setup
        SetupView {}
    }

    // ---------------------------------------------------------- controls
    Component {
        id: controls

        Item {
            id: controlsRoot

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: full.pad
                spacing: Kirigami.Units.smallSpacing

                Kirigami.InlineMessage {
                    Layout.fillWidth: true
                    visible: root.lastError !== ""
                    type: Kirigami.MessageType.Error
                    text: root.lastError
                    showCloseButton: true
                    onVisibleChanged: if (!visible) root.lastError = ""
                }
                Kirigami.InlineMessage {
                    readonly property var f: root.val("fault")
                    Layout.fillWidth: true
                    visible: root.has("fault") && f !== undefined && f !== 0 && f !== "0" && f !== "" && f !== false && f !== "normal"
                    type: Kirigami.MessageType.Error
                    icon.name: "dialog-warning"
                    text: i18n("The kettle reports a problem. Check that it has water and sits on its base.")
                }

                // the kettle grows and shrinks with the widget
                Item {
                    id: kettleArea
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    KettleGauge {
                        id: kettle
                        // fills the area; the drawing keeps its shape and centres itself
                        anchors.fill: parent
                        offline: !root.connected
                        value: root.has("temp_current") ? full.num(root.tempNow) : undefined
                        target: root.has("temp_set") ? full.num(root.tempTarget) : undefined
                        active: root.heating
                        warm: root.keepingWarm
                        unit: root.unit

                        interactive: root.connected && !root.busy
                        canKeepWarm: root.canKeepWarm
                        handleTip: root.heating ? i18n("Stop")
                                 : root.has("temp_set") && root.tempTarget !== undefined
                                     ? i18n("Start – heat to %1", full.tempLabel(root.tempTarget)) : i18n("Start")
                        onTemperatureClicked: tempPopup.open()
                        onHandleClicked: root.heating ? root.stopHeating() : root.requestStart(root.tempTarget)
                        onBaseClicked: warmPopup.open()
                        lidEnabled: true
                        onLidClicked: Plasmoid.internalAction("configure").trigger()
                    }
                }

                PlasmaComponents3.Label {
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.connected && root.has("remaining") && root.val("remaining") > 0
                    // only build the text when there is a value (avoids an i18n warning on every refresh)
                    text: visible ? i18n("%1 remaining", root.fmtMinutes(root.val("remaining"))) : ""
                    opacity: 0.8
                }
            }

            // dims just this widget (not the whole desktop) while a pop-up is open
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.35)
                opacity: tempPopup.visible || warmPopup.visible || confirmPopup.visible ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
            }

            // ================================================ temperature
            KettlePopup {
                id: tempPopup
                parent: controlsRoot
                title: i18n("Temperature")

                readonly property var spec: root.has("temp_set") ? root.roles.temp_set : ({})
                readonly property bool isEnum: spec.type === "Enum"
                // quick picks: the kettle's own list for Enum targets, otherwise the configured presets
                readonly property var presets: isEnum ? (spec.range || []) : (root.st ? root.st.boil_presets : [])
                property var chosen: 100

                onAboutToShow: {
                    const cur = isEnum ? root.tempTarget : full.num(root.tempTarget)
                    chosen = (cur !== undefined && cur !== null) ? cur : (presets.length ? presets[presets.length - 1] : 100)
                }

                PlasmaComponents3.Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: full.tempLabel(tempPopup.chosen)
                    font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 2.4
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                RowLayout {   // one evenly spaced row, so it always fits the card
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    uniformCellSizes: true
                    Repeater {
                        model: tempPopup.presets
                        delegate: PlasmaComponents3.Button {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: full.tempLabel(modelData).replace(full.degUnit, "")
                            checkable: true
                            checked: String(tempPopup.chosen) === String(modelData)
                                     || full.num(tempPopup.chosen) === full.num(modelData)
                            onClicked: tempPopup.chosen = modelData
                        }
                    }
                }
                PlasmaComponents3.Slider {
                    Layout.fillWidth: true
                    visible: !tempPopup.isEnum
                    from: tempPopup.spec.min !== undefined ? Math.max(tempPopup.spec.min, 30) : 40
                    to: tempPopup.spec.max !== undefined ? tempPopup.spec.max : 100
                    stepSize: Math.max(1, tempPopup.spec.step || 1)
                    snapMode: PlasmaComponents3.Slider.SnapAlways
                    value: full.num(tempPopup.chosen) || to
                    onMoved: tempPopup.chosen = Math.round(value)
                }
                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    PlasmaComponents3.Button {
                        text: i18n("Cancel")
                        flat: true
                        onClicked: tempPopup.close()
                    }
                    PlasmaComponents3.Button {
                        text: root.heating ? i18n("Change") : i18n("Save")
                        icon.name: "document-save"
                        visible: root.has("temp_set")
                        onClicked: {
                            root.setRole("temp_set", root.tempValueFor("temp_set", tempPopup.chosen))
                            tempPopup.close()
                        }
                    }
                    PlasmaComponents3.Button {
                        visible: !root.heating
                        text: i18n("Start")
                        icon.name: "media-playback-start"
                        highlighted: true
                        onClicked: {
                            tempPopup.close()
                            root.requestStart(tempPopup.chosen)
                        }
                    }
                }
            }

            // ================================================ keep warm
            KettlePopup {
                id: warmPopup
                parent: controlsRoot
                title: i18n("Keep warm")

                readonly property var timeSpec: root.has("warm_time") ? root.roles.warm_time : null
                readonly property var tempSpec: root.has("keep_warm_temp") ? root.roles.keep_warm_temp : null
                // duration choices in minutes (or the kettle's own list for Enum durations)
                readonly property var durations: {
                    if (!timeSpec) return []
                    if (timeSpec.type === "Enum")
                        return (timeSpec.range || []).filter(r => String(r) !== String(offValue))
                    const lo = Math.max(1, timeSpec.min || 0), hi = timeSpec.max || 360
                    let opts = [30, 60, 90, 120, 180, 240, 360].filter(m => m >= lo && m <= hi)
                    if (opts.indexOf(hi) < 0 && hi <= 720) opts.push(hi)
                    return opts
                }
                property var chosenTime: 0       // 0 = off
                property var chosenTemp: undefined

                // What to send to turn keep-warm off when there's no on/off switch:
                // 0 for a duration that allows it, or an "off"-like entry of an Enum
                // duration. null = this kettle can't be told "off" (so don't offer it).
                readonly property var offValue: {
                    if (root.has("keep_warm") || !timeSpec) return null
                    if (timeSpec.type === "Enum") {
                        const r = timeSpec.range || []
                        for (let i = 0; i < r.length; ++i)
                            if (/^(0|off|cancel|close|none)$/i.test(String(r[i]))) return r[i]
                        return null
                    }
                    return (timeSpec.min === undefined || timeSpec.min <= 0) ? 0 : null
                }
                readonly property bool canTurnOff: root.has("keep_warm") || offValue !== null

                // short labels so the choices fit on one row: 30 min, 1 h, 1½ h, 2 h
                function label(d) {
                    if (timeSpec && timeSpec.type === "Enum") return root.humanize(d)
                    const m = Math.round(Number(d) || 0)
                    if (m >= 60 && m % 60 === 30) return i18n("%1½ h", Math.floor(m / 60))
                    return root.fmtMinutes(m)
                }
                onAboutToShow: {
                    const t = root.val("warm_time")
                    const isOff = t === undefined || t === null || String(t) === String(offValue) || Number(t) === 0
                    const on = root.keepingWarm || (root.has("warm_time") && !isOff && !root.has("keep_warm"))
                                || !canTurnOff
                    const fallback = durations.length ? durations[Math.min(1, durations.length - 1)] : 1
                    // keep the kettle's current duration if it is one of the choices
                    const current = durations.find(d => String(d) === String(t))
                    chosenTime = on ? (current !== undefined ? current : (!isOff && t ? t : fallback)) : 0
                    chosenTemp = root.val("keep_warm_temp")
                }

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: warmPopup.chosenTime === 0
                        ? i18n("Keep warm is off.")
                        : warmPopup.timeSpec ? i18n("Keep the water warm for %1 after it heats.", warmPopup.label(warmPopup.chosenTime))
                                             : i18n("Keep the water warm after it heats.")
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    PlasmaComponents3.Button {
                        visible: warmPopup.canTurnOff
                        text: i18n("Off")
                        checkable: true
                        checked: warmPopup.chosenTime === 0
                        onClicked: warmPopup.chosenTime = 0
                    }
                    PlasmaComponents3.Button {   // kettles with an on/off switch but no duration
                        visible: !warmPopup.timeSpec
                        text: i18n("On")
                        checkable: true
                        checked: warmPopup.chosenTime !== 0
                        onClicked: warmPopup.chosenTime = 1
                    }
                    Repeater {
                        model: warmPopup.durations
                        delegate: PlasmaComponents3.Button {
                            text: warmPopup.label(modelData)
                            checkable: true
                            checked: String(warmPopup.chosenTime) === String(modelData)
                            onClicked: warmPopup.chosenTime = modelData
                        }
                    }
                }
                PlasmaComponents3.Label {
                    visible: warmPopup.tempSpec !== null && warmPopup.chosenTime !== 0
                    text: i18n("Keep it at")
                    opacity: 0.8
                }
                Flow {
                    Layout.fillWidth: true
                    visible: warmPopup.tempSpec !== null && warmPopup.chosenTime !== 0
                    spacing: Kirigami.Units.smallSpacing
                    Repeater {
                        model: warmPopup.tempSpec
                               ? (warmPopup.tempSpec.type === "Enum" ? warmPopup.tempSpec.range : (root.st ? root.st.warm_presets : []))
                               : []
                        delegate: PlasmaComponents3.Button {
                            width: Math.max(implicitWidth, Kirigami.Units.gridUnit * 3)
                            text: full.tempLabel(modelData).replace(full.degUnit, "")
                            checkable: true
                            checked: full.num(warmPopup.chosenTemp) === full.num(modelData)
                            onClicked: warmPopup.chosenTemp = modelData
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    PlasmaComponents3.Button {
                        text: i18n("Cancel")
                        flat: true
                        onClicked: warmPopup.close()
                    }
                    PlasmaComponents3.Button {
                        text: i18n("Save")
                        icon.name: "dialog-ok"
                        highlighted: true
                        onClicked: {
                            const on = warmPopup.chosenTime !== 0
                            const v = {}
                            if (warmPopup.tempSpec && on && warmPopup.chosenTemp !== undefined)
                                v.keep_warm_temp = root.tempValueFor("keep_warm_temp", warmPopup.chosenTemp)
                            if (warmPopup.timeSpec && on)
                                v.warm_time = warmPopup.chosenTime
                            else if (warmPopup.timeSpec && !root.has("keep_warm") && warmPopup.offValue !== null)
                                v.warm_time = warmPopup.offValue
                            if (root.has("keep_warm"))
                                v.keep_warm = on
                            root.setValues(v)
                            warmPopup.close()
                        }
                    }
                }
            }

            // ================================================ water check
            // Driven by root.waterCheckPending, which root.requestStart() sets
            // from any start control (including the panel icon's middle-click).
            KettlePopup {
                id: confirmPopup
                parent: controlsRoot
                title: i18n("Is there water in the kettle?")
                function sync() {
                    if (root.waterCheckPending && !opened) open()
                    else if (!root.waterCheckPending && (opened || visible)) close()
                }
                // the popup may be created after the request (first expand), so check on creation too
                Component.onCompleted: Qt.callLater(sync)
                Connections {
                    target: root
                    function onWaterCheckPendingChanged() { confirmPopup.sync() }
                }
                onClosed: root.waterCheckPending = false
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: i18n("Only start the kettle when it has water in it and is sitting on its base.")
                }
                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    PlasmaComponents3.Button {
                        text: i18n("Cancel")
                        flat: true
                        onClicked: confirmPopup.close()
                    }
                    PlasmaComponents3.Button {
                        text: i18n("Yes, start")
                        icon.name: "media-playback-start"
                        highlighted: true
                        onClicked: {
                            const t = root.waterCheckTemp
                            confirmPopup.close()
                            if (root.connected) root.startHeating(t)
                        }
                    }
                }
            }
        }
    }
}

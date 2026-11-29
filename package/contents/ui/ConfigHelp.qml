/*
 * Settings page: a short, friendly guide to using the widget.
 * SPDX-FileCopyrightText: 2026 Tony Ayre <me@tonyayre.net>
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtCore
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as P5Support
import "launch.js" as Launch

KCM.SimpleKCM {
    id: page

    // the dialog injects every config key into every page
    property int cfg_port
    property int cfg_pollSeconds
    property bool cfg_showTemperature
    property bool cfg_notifyReady
    property bool cfg_middleClickToggles
    property bool cfg_confirmStart

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source.indexOf("# wizard") >= 0) page.noTerminal = data["exit code"] === Launch.NO_TERMINAL
        }
        function run(cmd) { connectSource(cmd + " #" + Date.now()) }
    }
    property bool noTerminal: false

    component Badge: Rectangle {
        property int n
        width: Kirigami.Units.gridUnit * 1.4
        height: width
        radius: width / 2
        color: Kirigami.Theme.highlightColor
        QQC2.Label {
            anchors.centerIn: parent
            text: parent.n
            color: Kirigami.Theme.highlightedTextColor
            font.bold: true
        }
    }
    component Tip: RowLayout {
        property int n
        property string title
        property string body
        Layout.fillWidth: true
        spacing: Kirigami.Units.largeSpacing
        Badge { n: parent.n; Layout.alignment: Qt.AlignTop }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            QQC2.Label { text: parent.parent.title; font.bold: true; Layout.fillWidth: true; wrapMode: Text.Wrap }
            QQC2.Label { text: parent.parent.body; Layout.fillWidth: true; wrapMode: Text.Wrap; opacity: 0.85 }
        }
    }
    component Section: Kirigami.Heading {
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.largeSpacing
        level: 3
        wrapMode: Text.Wrap
    }
    component Para: QQC2.Label {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Heading {
            level: 2
            text: i18n("Using MyKettle")
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.gridUnit

            // a sample kettle with the three tap targets marked
            Item {
                Layout.alignment: Qt.AlignTop
                implicitWidth: Kirigami.Units.gridUnit * 10
                implicitHeight: sample.height
                KettleGauge {
                    id: sample
                    width: parent.width
                    height: width * vh / vw
                    value: 62
                    target: 90
                    active: false   // a still picture: no animation while settings are open
                    warm: false
                }
                // numbered markers on the four things you can tap
                Badge { n: 1; x: sample.px(50) - width / 2; y: sample.py(45) - height / 2 }   // above the temperature
                Badge { n: 2; x: sample.px(87) - width / 2; y: sample.py(57) - height / 2 }   // handle
                Badge { n: 3; x: sample.px(50) - width / 2; y: sample.py(94.2) - height / 2 } // base
                Badge { n: 4; x: sample.px(72) - width / 2; y: sample.py(32.5) - height / 2 } // lid
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: Kirigami.Units.largeSpacing
                Tip {
                    n: 1
                    title: i18n("Tap the temperature")
                    body: i18n("Pick how hot you want the water: tap a quick pick or drag the slider, then Save, or Start to heat straight away.")
                }
                Tip {
                    n: 2
                    title: i18n("Tap the handle")
                    body: i18n("Starts the kettle at the temperature already set. Tap it again to stop.")
                }
                Tip {
                    n: 3
                    title: i18n("Tap the base")
                    body: i18n("Keep the water warm after it heats, and choose for how long.")
                }
                Tip {
                    n: 4
                    title: i18n("Tap the lid")
                    body: i18n("Opens these settings.")
                }
            }
        }

        Section { text: i18n("Reading the kettle") }
        Para {
            text: i18n("The water rises with the temperature and changes colour as it warms: blue when cold, amber when hot and red at boiling. The dashed line marks the temperature you've chosen; hover over it to see the number. Bubbles and steam mean it's heating; a light on the base shows red while heating and amber while keeping warm.")
        }

        Section { text: i18n("From the panel") }
        Para {
            text: i18n("The panel icon shows the water temperature and pulses while heating. Click it to open the kettle, or middle-click it to start and stop without opening anything (you can turn this off on the General page).")
        }

        Section { text: i18n("\"Offline\"") }
        Para {
            text: i18n("The kettle is unplugged, switched off at the wall, or out of Wi-Fi range. Nothing needs fixing: MyKettle reconnects by itself within a minute of the kettle being plugged back in.")
        }

        Section { text: i18n("Something not working?") }
        Para {
            text: i18n("If the kettle stays offline while it's plugged in, its network address or key may have changed (for example after re-pairing it in the phone app). Running the setup wizard again fixes this. The Kettle Setup page also has a diagnostics check.")
        }
        RowLayout {
            QQC2.Button {
                icon.name: "tools-wizard"
                text: i18n("Run Setup Wizard…")
                onClicked: exec.run(Launch.setupWizardCommand() + " # wizard")
            }
            QQC2.Button {
                icon.name: "help-contents"
                text: i18n("Full Setup Guide")
                onClicked: Qt.openUrlExternally(StandardPaths.writableLocation(StandardPaths.GenericDataLocation) + "/mykettle/docs/SETUP.md")
            }
        }
        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: page.noTerminal
            type: Kirigami.MessageType.Warning
            text: i18n("No terminal program found. Open a terminal and run:  mykettle setup")
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.largeSpacing
            visible: true
            type: Kirigami.MessageType.Information
            text: i18n("Safety: only start the kettle when it has water in it and is on its base. You can make MyKettle ask every time on the General page.")
        }
    }
}

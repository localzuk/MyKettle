/*
 * Small centred pop-up card used for the temperature, keep-warm and
 * "water in the kettle?" questions. Children go into a ColumnLayout.
 * SPDX-FileCopyrightText: 2026 Tony Ayre <me@tonyayre.net>
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

QQC2.Popup {
    id: popup

    property string title
    default property alias content: column.data

    // set `parent` to the widget's own area: the card is centred on it.
    // (The default, the window overlay, would centre it on the whole desktop.)
    anchors.centerIn: parent
    width: Math.min(parent ? parent.width - Kirigami.Units.smallSpacing * 2 : 0, Kirigami.Units.gridUnit * 18)
    modal: true
    dim: false   // the widget dims its own area instead of the whole desktop
    focus: true
    padding: Kirigami.Units.largeSpacing * 1.5
    closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside

    background: Rectangle {
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        Kirigami.Theme.inherit: false
        color: Kirigami.Theme.backgroundColor
        radius: Kirigami.Units.cornerRadius * 2
        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.15)
        border.width: 1
    }

    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.shortDuration } }
    exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Kirigami.Units.shortDuration } }

    contentItem: ColumnLayout {
        id: column
        spacing: Kirigami.Units.largeSpacing
        Kirigami.Heading {
            Layout.fillWidth: true
            level: 3
            text: popup.title
            wrapMode: Text.Wrap
        }
    }
}

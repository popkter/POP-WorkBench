import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import "../theme"

RowLayout {
    readonly property var _visualPalette: Theme.paletteFor(this)

    id: root
    property string title: ""
    property string description: ""
    property string iconName: "info"
    property bool destructive: false
    spacing: Theme.space12

    Rectangle {
        Layout.alignment: Qt.AlignTop
        Layout.preferredWidth: Theme.controlHeight
        Layout.preferredHeight: Theme.controlHeight
        radius: Theme.radiusMedium
        color: root.destructive ? _visualPalette.errorContainer : _visualPalette.primaryContainer
        MaterialIcon {
            anchors.centerIn: parent
            icon: root.iconName
            iconSize: 22
            color: root.destructive ? _visualPalette.errorColor : _visualPalette.primaryText
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        spacing: Theme.space4
        HoverTips {
            anchors.fill: undefined
            Layout.fillWidth: true
            implicitWidth: titleText.implicitWidth
            implicitHeight: titleText.implicitHeight
            hovered: titleMouse.containsMouse
            available: titleText.truncated
            text: root.title
            foreground: Text {
                id: titleText
                anchors.fill: parent
                text: root.title
                textFormat: Text.PlainText
                color: _visualPalette.textPrimary
                font.pixelSize: Theme.fontSectionTitle
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
            MouseArea { id: titleMouse; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
        }
        HoverTips {
            anchors.fill: undefined
            Layout.fillWidth: true
            implicitWidth: descriptionText.implicitWidth
            implicitHeight: descriptionText.implicitHeight
            visible: root.description.length > 0
            hovered: descriptionMouse.containsMouse
            available: descriptionText.truncated
            text: root.description
            foreground: Text {
                id: descriptionText
                anchors.fill: parent
                text: root.description
                textFormat: Text.PlainText
                color: _visualPalette.textSecondary
                font.pixelSize: Theme.fontSupporting
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
            }
            MouseArea { id: descriptionMouse; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
        }
    }
}

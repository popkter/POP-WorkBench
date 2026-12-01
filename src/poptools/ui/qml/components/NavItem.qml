import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import "../theme"

Item {
    readonly property var _visualPalette: Theme.paletteFor(this)

    id: root
    clip: !compact
    required property string label
    required property string iconName
    property string shortcutText: ""
    property bool selected: false
    property bool compact: false
    property bool dense: false
    property bool hoverDelayElapsed: false
    property bool hoverDismissed: false
    readonly property bool labelExpanded: compact && mouseArea.containsMouse && hoverDelayElapsed
    signal clicked()

    implicitHeight: compact ? Theme.navigationItemHeight : (dense ? Theme.controlHeightLarge : 52)

    Rectangle {
        id: iconBackground
        objectName: "navItemBackground"
        readonly property int inset: root.compact ? Theme.navigationItemInset : 0
        readonly property real baseWidth: Math.max(0, root.width - 2 * inset)
        x: inset
        y: inset
        height: root.height - 2 * inset
        width: baseWidth + (root.labelExpanded ? hoverLabel.implicitWidth + Theme.space12 : 0)
        radius: root.compact ? Theme.radiusSmall : Theme.radiusMedium
        color: root.selected ? _visualPalette.navigationSelected
            : (mouseArea.containsMouse || width > baseWidth ? _visualPalette.navigationHover : "transparent")

        Behavior on width {
            enabled: root.compact && !root.hoverDismissed
            NumberAnimation { duration: Theme.tooltipMotionDuration; easing.type: Easing.OutCubic }
        }

        Text {
            id: hoverLabel
            objectName: "navItemHoverLabel"
            x: iconBackground.baseWidth
            width: Math.max(0, iconBackground.width - x - Theme.space12)
            anchors.verticalCenter: parent.verticalCenter
            clip: true
            visible: root.compact && width > 0
            text: root.label + (root.shortcutText.length > 0 ? " (" + root.shortcutText + ")" : "")
            color: root.selected ? _visualPalette.navigationActiveIcon : _visualPalette.textPrimary
            font.pixelSize: Theme.fontCaption
            font.weight: Font.Medium
        }
    }

    RowLayout {
        parent: iconBackground
        z: 1
        x: (root.compact ? 0 : Theme.space16) - iconBackground.inset
        y: -iconBackground.inset
        width: root.width - (root.compact ? 0 : Theme.space16 + Theme.space12)
        height: root.height
        spacing: root.compact ? 0 : Theme.space12

        Item { visible: root.compact; Layout.fillWidth: true }
        MaterialIcon {
            icon: root.iconName
            iconSize: root.compact ? _visualPalette.navigationIconSize : 21
            renderType: Text.QtRendering
            color: root.selected ? (_visualPalette.navigationActiveIcon)
                                 : (_visualPalette.navigationIcon)
            Layout.preferredWidth: root.compact ? _visualPalette.navigationIconSize : 24
            Layout.preferredHeight: root.compact ? _visualPalette.navigationIconSize : 32
            Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
        }
        Text {
            visible: !root.compact
            text: root.label
            color: root.selected ? _visualPalette.primary : _visualPalette.textPrimary
            font.pixelSize: Theme.fontComponentTitle
            font.weight: root.selected ? Font.Bold : Font.Medium
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            elide: Text.ElideRight
        }
        Item { visible: root.compact; Layout.fillWidth: true }
    }

    Timer {
        id: hoverDelay
        interval: Theme.tooltipDelay
        onTriggered: root.hoverDelayElapsed = true
    }

    MouseArea {
        id: mouseArea
        z: 0
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: {
            root.hoverDismissed = false
            if (root.compact)
                hoverDelay.restart()
        }
        onExited: {
            hoverDelay.stop()
            root.hoverDelayElapsed = false
        }
        onClicked: {
            hoverDelay.stop()
            root.hoverDismissed = true
            root.hoverDelayElapsed = false
            root.clicked()
        }
    }
}

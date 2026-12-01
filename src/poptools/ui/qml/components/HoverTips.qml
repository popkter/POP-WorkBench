import QtQuick
import QtQuick.Controls
import "../theme"

Item {
    id: root
    readonly property var _visualPalette: Theme.paletteFor(this)
    property string text: ""
    property bool hovered: false
    property bool available: true
    property Item activationSource: null
    property int maximumWidth: 360
    property int expansionDirection: Qt.Vertical
    property color textColor: _visualPalette.textPrimary
    property alias background: surface.data
    property alias foreground: controlContent.data
    readonly property bool sideways: expansionDirection === Qt.Horizontal
    readonly property bool opened: reveal === 1
    readonly property bool canShow: hovered && available && visible && enabled
        && text.length > 0 && !dismissed
    property bool dismissed: false
    property real reveal: 0

    anchors.fill: parent

    readonly property Item overlay: Overlay.overlay
    readonly property rect controlBounds: {
        if (!overlay || reveal === 0)
            return Qt.rect(0, 0, width, height)
        let item = root
        while (item && item !== overlay) {
            item.x
            item.y
            item.width
            item.height
            item = item.parent
        }
        const start = root.mapToItem(overlay, 0, 0)
        const end = root.mapToItem(overlay, width, height)
        return Qt.rect(start.x, start.y, end.x - start.x, end.y - start.y)
    }
    readonly property real horizontalScale: width > 0 ? controlBounds.width / width : 1
    readonly property real verticalScale: height > 0 ? controlBounds.height / height : 1
    readonly property real spaceLeft: Math.max(0, controlBounds.x / Math.max(0.01, horizontalScale))
    readonly property real spaceRight: overlay ? Math.max(0,
        (overlay.width - controlBounds.x - controlBounds.width) / Math.max(0.01, horizontalScale)) : maximumWidth
    readonly property real spaceAbove: Math.max(0, controlBounds.y / Math.max(0.01, verticalScale))
    readonly property real spaceBelow: overlay ? Math.max(0,
        (overlay.height - controlBounds.y - controlBounds.height) / Math.max(0.01, verticalScale)) : textHeight
    readonly property real textWidth: Math.min(maximumWidth, label.implicitWidth + 2 * Theme.space12)
    readonly property real textHeight: label.implicitHeight + 2 * Theme.space8
    readonly property bool opensForward: sideways
        ? spaceRight >= textWidth || spaceRight >= spaceLeft
        : spaceAbove < textHeight && spaceBelow > spaceAbove
    readonly property real extension: Math.min(sideways ? textWidth : textHeight,
        sideways ? Math.max(spaceLeft, spaceRight) : Math.max(spaceAbove, spaceBelow))

    onHoveredChanged: if (!hovered) dismissed = false
    onCanShowChanged: {
        if (canShow)
            showDelay.restart()
        else
            collapse(false)
    }
    onVisibleChanged: if (!visible) collapse(true)

    function collapse(immediate) {
        showDelay.stop()
        motion.stop()
        if (immediate)
            reveal = 0
        else if (reveal > 0) {
            motion.to = 0
            motion.restart()
        }
    }

    function dismiss() {
        if (hovered)
            dismissed = true
        collapse(true)
    }

    Timer {
        id: showDelay
        interval: Theme.tooltipDelay
        onTriggered: {
            motion.to = 1
            motion.restart()
        }
    }

    NumberAnimation {
        id: motion
        target: root
        property: "reveal"
        duration: Theme.tooltipMotionDuration
        easing.type: Easing.OutCubic
    }

    TapHandler {
        enabled: !root.activationSource && root.hovered && root.available
        gesturePolicy: TapHandler.DragThreshold
        onTapped: root.dismiss()
    }

    Connections {
        target: root.activationSource
        function onClicked() { root.dismiss() }
    }

    Item {
        // Move the actual surface and its foreground together so the expanded part
        // can cross a list or toolbar's clip without changing its click target.
        parent: root.reveal > 0 && root.overlay ? root.overlay : root
        x: parent === root ? 0 : root.controlBounds.x
        y: parent === root ? 0 : root.controlBounds.y
        width: root.width
        height: root.height
        visible: root.visible
        z: parent === root ? 0 : 100
        transform: Scale {
            xScale: root.horizontalScale
            yScale: root.verticalScale
        }

        Item {
            id: surface
            objectName: "hoverTipSurface"
            readonly property real grownSize: root.extension * root.reveal
            x: root.sideways ? (root.opensForward ? 0 : -grownSize)
                : Math.max(-root.spaceLeft, Math.min((root.width - width) / 2,
                    root.spaceRight + root.width - width))
            y: !root.sideways && !root.opensForward ? -grownSize : 0
            width: root.width + (root.sideways ? grownSize
                : Math.min(root.spaceLeft + root.spaceRight, Math.max(0, root.textWidth - root.width)) * root.reveal)
            height: root.height + (root.sideways ? 0 : grownSize)

            Rectangle {
                anchors.fill: parent
                visible: surface.children.length === 1
                    && (root.reveal > 0 || (root.hovered && root.available && root.enabled))
                radius: Theme.radiusSmall
                color: _visualPalette.surfaceContainer
            }
        }

        Item {
            id: controlContent
            objectName: "hoverTipControlContent"
            anchors.fill: parent
        }

        Item {
            id: viewport
            objectName: "hoverTipReveal"
            visible: root.reveal > 0
            x: root.sideways ? (root.opensForward ? root.width : -width) : surface.x
            y: root.sideways ? 0 : (root.opensForward ? root.height : -height)
            width: root.sideways ? surface.grownSize : surface.width
            height: root.sideways ? root.height : surface.grownSize
            clip: true

            Text {
                id: label
                x: root.sideways && !root.opensForward ? parent.width - width - Theme.space12 : Theme.space12
                y: !root.sideways && !root.opensForward ? parent.height - height : 0
                width: Math.max(0, (root.sideways ? root.extension : parent.width) - 2 * Theme.space12)
                height: root.sideways ? root.height : root.extension
                text: root.text
                color: root.textColor
                font.pixelSize: Theme.fontCaption
                font.weight: Font.Medium
                horizontalAlignment: root.sideways ? (root.opensForward ? Text.AlignLeft : Text.AlignRight)
                                                    : Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
        }
    }
}

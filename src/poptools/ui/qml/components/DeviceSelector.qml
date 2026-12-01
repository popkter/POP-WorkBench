import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

Column {
    readonly property var _visualPalette: Theme.paletteFor(this)

    id: root
    objectName: "toolDeviceSelector"
    required property var controller
    required property string toolId
    property bool requiredDevice: false
    property bool explicitTarget: false
    property bool compact: false
    property bool captionAction: false
    property bool iconOnly: false
    property bool showHoverTips: true
    property bool inlineMode: false
    property bool inlineExpanded: false
    property real uiScale: 1
    property real controlHeight: iconOnly ? LauncherStyle.decadeCardActionSize : compact ? Theme.captionActionHeight : 41
    property real labelFontSize: Theme.fontSupporting
    property bool outlined: false
    readonly property bool popupVisible: inlineMode ? inlineExpanded : devicePopup.opened
    property int stateRevision: 0
    readonly property var deviceState: {
        const revision = stateRevision
        return visible && controller
            ? controller.selectedAndroidDevice
            : ({ serial: "", available: false, label: "未检测到 Android 设备" })
    }
    spacing: 6
    Connections {
        target: root.controller
        function onStateChanged() { root.stateRevision += 1 }
    }
    onToolIdChanged: closeDeviceMenu()
    onVisibleChanged: { if (!visible) closeDeviceMenu() }
    onInlineModeChanged: closeDeviceMenu()

    function closeDeviceMenu() {
        inlineExpanded = false
        devicePopup.close()
    }

    function positionDeviceMenu() {
        const point = selector.mapToItem(Overlay.overlay, 0, selector.height)
        const desiredX = root.compact ? point.x + selector.width - devicePopup.width : point.x
        devicePopup.x = Math.max(8, Math.min(desiredX,
                              Overlay.overlay.width - devicePopup.width - 8))
        devicePopup.y = point.y + 6 + devicePopup.height <= Overlay.overlay.height - 8
            ? point.y + 6 : Math.max(8, point.y - selector.height - devicePopup.height - 6)
    }
    function openDeviceMenu() {
        if (root.inlineMode && root.inlineExpanded) {
            closeDeviceMenu()
            return
        }
        if (!root.controller) return
        root.controller.refreshAndroidDevices()
        if (!root.visible || root.deviceState.pluginMissing) return
        if (root.inlineMode) {
            inlineExpanded = true
            return
        }
        positionDeviceMenu()
        devicePopup.open()
        Qt.callLater(positionDeviceMenu)
    }

    Text {
        visible: !root.compact
        text: "目标设备" + (root.requiredDevice ? " *" : "")
        color: _visualPalette.textPrimary
        font.pixelSize: Theme.fontCaption
        font.weight: Font.DemiBold
    }
    Item {
        id: selector
        readonly property bool captionHighlight: root.captionAction && _visualPalette.glassMode
            && enabled && (selectorMouse.containsMouse || selectorMouse.pressed || root.popupVisible)
        width: parent.width
        height: root.controlHeight
        activeFocusOnTab: true
        Accessible.role: Accessible.ComboBox
        Accessible.name: "目标设备：" + root.deviceState.label
        Accessible.onPressAction: root.openDeviceMenu()
        Keys.onSpacePressed: root.openDeviceMenu()
        Keys.onReturnPressed: root.openDeviceMenu()
        HoverTips {
            id: deviceTip
            objectName: "deviceSelectorHoverTip"
            hovered: selectorMouse.containsMouse
            activationSource: selectorMouse
            available: root.showHoverTips && root.compact && !root.popupVisible
            text: root.deviceState.label
            background: Rectangle {
                anchors.fill: parent
                radius: root.outlined ? Theme.radiusControl * root.uiScale
                    : root.iconOnly ? Theme.radiusSmall : root.compact ? Theme.radiusTiny : Theme.radiusConsole
                color: deviceTip.reveal > 0 ? _visualPalette.surfaceContainer : selector.captionHighlight ? "transparent"
                    : root.outlined ? (_visualPalette.glassMode ? "transparent" : selectorMouse.containsMouse
                    || root.popupVisible ? _visualPalette.surfaceContainer : _visualPalette.surfaceContainerLow)
                    : root.iconOnly ? (selectorMouse.containsMouse || root.popupVisible ? _visualPalette.primaryContainer : LauncherStyle.decadeCardActionFill) : root.compact
                    ? (selectorMouse.containsMouse || root.popupVisible ? _visualPalette.navigationHover : "transparent")
                    : selectorMouse.containsMouse ? _visualPalette.surfaceContainer : _visualPalette.surfaceContainerLow
                border.width: root.outlined ? 1 : root.iconOnly ? Theme.borderWidthThin : root.compact ? 0 : 1
                border.color: root.iconOnly ? LauncherStyle.decadeCardActionBorder : _visualPalette.outlineVariant
                GlassSurface {
                    anchors.fill: parent; cornerRadius: parent.radius; z: -0.5
                    visible: _visualPalette.glassMode && root.outlined
                    tintColor: _visualPalette.surfaceContainerLow
                }
                GlassListHighlight {
                    anchors.fill: parent
                    cornerRadius: parent.radius
                    selected: selector.captionHighlight
                    pressed: selectorMouse.pressed
                    // The expanded visual must leave hover tracking to the selector.
                    pointerReactive: deviceTip.reveal === 0
                }
            }
            foreground: [
                RowLayout {
                    visible: !root.iconOnly
                    anchors.fill: parent
                    anchors.leftMargin: (root.compact ? 8 : 13) * root.uiScale
                    anchors.rightMargin: (root.compact ? 6 : 10) * root.uiScale
                    spacing: (root.compact ? 6 : 10) * root.uiScale
                    MaterialIcon {
                        icon: "smartphone"; iconSize: (root.compact ? 16 : 19) * root.uiScale
                        color: root.deviceState.available ? _visualPalette.success : _visualPalette.textSecondary
                    }
                    Text {
                        objectName: "deviceSelectorLabel"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: !root.compact ? root.deviceState.label
                            : !root.deviceState.serial
                              ? (root.deviceState.pluginMissing ? "安装 Android 插件" : "选择设备")
                              : root.deviceState.available
                                ? (root.deviceState.name || root.deviceState.label) : root.deviceState.label
                        color: root.compact ? _visualPalette.chromeForeground : _visualPalette.textPrimary
                        font.pixelSize: root.labelFontSize * root.uiScale
                        elide: root.compact ? Text.ElideRight : Text.ElideMiddle
                    }
                    Text {
                        visible: !root.compact
                        text: root.deviceState.available ? "已连接"
                            : root.deviceState.serial ? "不可用" : "未选择"
                        color: root.deviceState.available ? _visualPalette.success : _visualPalette.textSecondary
                        font.pixelSize: Theme.fontSmall
                    }
                    MaterialIcon {
                        icon: root.popupVisible ? "expand_less" : "expand_more"
                        iconSize: (root.compact ? 14 : 18) * root.uiScale
                        color: root.compact ? _visualPalette.chromeForeground : _visualPalette.textSecondary
                    }
                },
                Item {
                    objectName: "deviceSelectorPhoneIcon"
                    visible: root.iconOnly
                    anchors.centerIn: parent
                    width: 24; height: 24
                    Rectangle {
                        objectName: "deviceSelectorPhoneFrame"
                        anchors.centerIn: parent
                        width: 13; height: 21
                        radius: 2
                        color: "transparent"
                        border.width: 1.5
                        border.color: _visualPalette.textPrimary
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 3
                            width: 2; height: 2; radius: 1
                            color: _visualPalette.textPrimary
                        }
                    }
                }
            ]
        }
        MouseArea {
            id: selectorMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openDeviceMenu()
        }
    }
    Text {
        width: parent.width
        visible: !root.compact
            && (root.explicitTarget || (root.requiredDevice && !root.deviceState.available))
        text: root.explicitTarget
            ? "脚本已指定目标，界面选择仅作用于未指定目标的调用。"
            : root.deviceState.serial ? "原设备不可用，请重新连接或选择其他设备。"
            : "运行前请选择已连接的 Android 设备。"
        color: _visualPalette.textSecondary
        font.pixelSize: Theme.fontSmall
        wrapMode: Text.WordWrap
    }

    Popup {
        id: devicePopup
        objectName: "toolDevicePopup"
        parent: Overlay.overlay
        width: Math.min(root.compact ? 240 : root.width,
            Overlay.overlay ? Overlay.overlay.width - 16 : root.width)
        padding: Theme.space8
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: AppPopupSurface {
            fillColor: _visualPalette.glassMode ? _visualPalette.popupSurface : _visualPalette.surfaceContainerLow
            minimumOpacity: Theme.glassMaterial.tooltipOpacity === undefined
                ? 0.97 : Theme.glassMaterial.tooltipOpacity
            outlineColor: _visualPalette.outlineVariant
            cornerRadius: Theme.radiusMedium
        }
        onHeightChanged: { if (opened) root.positionDeviceMenu() }
        contentItem: AndroidDevicePicker {
            controller: root.controller
            deviceState: root.deviceState
            explicitTarget: root.compact && root.explicitTarget
            onDeviceSelected: root.closeDeviceMenu()
        }
    }
}

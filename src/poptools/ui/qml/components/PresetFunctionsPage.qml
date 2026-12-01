pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

Rectangle {
    readonly property var _visualPalette: Theme.paletteFor(this)

    id: root

    required property var controller
    required property var parentWindow
    required property var parameterValues
    required property var presetUtilities
    required property var androidBackend
    required property var jiraFeishuBackend
    property var videoBackend: null
    property bool compact: false
    property bool overlaysVisible: false
    property bool actionsInTitleBar: false
    property real preferredContentWidth: 288
    property real resizedToolListWidth: minimumToolListWidth
    property real expandedToolListWidth: Math.min(preferredContentWidth, maximumToolListWidth)
    readonly property int listInset: Theme.space16
    readonly property int rowPadding: Theme.space8
    readonly property int iconTileSize: 30
    readonly property int minimumToolListWidth: iconTileSize + 2 * (listInset + rowPadding)
    readonly property real maximumToolListWidth: Math.max(minimumToolListWidth, Math.floor(width * 0.46))

    color: "transparent"

    readonly property string selectedPresetCommand:
        root.controller.selectedTool && root.controller.selectedTool.executor
            ? root.controller.selectedTool.executor.command : ""

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            id: listPanel
            objectName: "presetListPanel"
            Layout.preferredWidth: root.resizedToolListWidth
            Layout.minimumWidth: root.minimumToolListWidth
            Layout.maximumWidth: root.maximumToolListWidth
            Layout.fillHeight: true
            radius: Theme.radiusMedium
            color: _visualPalette.glassMode ? "transparent" : _visualPalette.surfaceContainerLow
            GlassSurface { anchors.fill: parent; cornerRadius: parent.radius; z: -0.5 }

            clip: true

            ListView {
                id: toolList
                objectName: "presetToolList"
                anchors.fill: parent
                anchors.margins: root.listInset
                model: root.controller.toolsModel
                spacing: Theme.space4
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {
                    parent: listPanel
                    x: listPanel.width - width - Theme.space4
                    y: toolList.y
                    height: toolList.height
                    policy: ScrollBar.AsNeeded
                }

                delegate: Item {
                    id: toolRow
                    required property string toolId
                    required property string title
                    required property string description
                    required property string iconName
                    required property bool selected
                    width: toolList.width
                    Accessible.role: Accessible.Button
                    Accessible.name: title
                    Accessible.onPressAction: root.controller.selectTool(toolId)
                    height: rowContent.implicitHeight + 2 * root.rowPadding
                    HoverTips {
                        id: tip
                        objectName: "presetRowHoverTip"
                        expansionDirection: Qt.Horizontal
                        hovered: toolMouse.containsMouse
                        activationSource: toolMouse
                        available: contentViewport.width < rowContent.width
                            && !resizeHandle.pressed && !root.overlaysVisible
                        text: toolRow.title
                        textColor: toolRow.selected ? _visualPalette.primaryText : _visualPalette.textPrimary
                        background: Rectangle {
                            anchors.fill: parent
                            radius: Theme.radiusSmall
                            color: _visualPalette.glassMode
                                ? (tip.reveal > 0 ? _visualPalette.surface : "transparent")
                                : toolRow.selected ? _visualPalette.primaryContainer
                                : (toolMouse.containsMouse || tip.reveal > 0 ? _visualPalette.surfaceContainer : "transparent")
                            GlassListHighlight {
                                anchors.fill: parent
                                cornerRadius: parent.radius
                                selected: toolRow.selected
                                hovered: toolMouse.containsMouse || tip.reveal > 0
                                // The raised glass surface must leave hover tracking to the row.
                                pointerReactive: tip.reveal === 0
                            }
                        }
                        foreground: Item {
                            id: contentViewport
                            objectName: "presetRowContentViewport"
                            anchors.fill: parent
                            anchors.margins: root.rowPadding
                            clip: true

                            RowLayout {
                                id: rowContent
                                width: root.expandedToolListWidth - 2 * (root.listInset + root.rowPadding)
                                height: parent.height
                                spacing: Theme.space12
                                Rectangle {
                                    Layout.preferredWidth: root.iconTileSize
                                    Layout.preferredHeight: root.iconTileSize
                                    Layout.fillHeight: true
                                    radius: Theme.radiusSmall
                                    color: _visualPalette.glassMode ? "transparent" : _visualPalette.surface
                                    GlassSurface { anchors.fill: parent; cornerRadius: parent.radius; tintColor: _visualPalette.surface; z: -0.5 }
                                    MaterialIcon { anchors.centerIn: parent; icon: toolRow.iconName || "terminal"; iconSize: 19; color: toolRow.selected ? _visualPalette.primary : _visualPalette.secondary }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Text { Layout.fillWidth: true; text: toolRow.title; color: toolRow.selected ? _visualPalette.primary : _visualPalette.textPrimary; font.pixelSize: Theme.fontBody; font.weight: toolRow.selected ? Font.Bold : Font.Normal; elide: Text.ElideRight }
                                    Text { Layout.fillWidth: true; text: toolRow.description; color: _visualPalette.textSecondary; font.pixelSize: Theme.fontMicro; elide: Text.ElideRight }
                                }
                                MaterialIcon { icon: "chevron_right"; iconSize: 18; color: toolRow.selected ? _visualPalette.primary : _visualPalette.textSecondary }
                            }
                        }
                    }

                    MouseArea {
                        id: toolMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.controller.selectTool(toolRow.toolId)
                    }
                }
            }
        }

        Item {
            objectName: "presetListDivider"
            Layout.preferredWidth: Theme.scriptPanelGap
            Layout.fillHeight: true

            Rectangle {
                objectName: "presetListGrip"
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.max(8, Math.min(parent.height - height - 8, resizeHandle.mouseY - height / 2))
                width: 4
                height: 40
                radius: width / 2
                visible: resizeHandle.containsMouse || resizeHandle.pressed
                color: resizeHandle.pressed ? _visualPalette.primary : _visualPalette.terminalMuted
            }

            MouseArea {
                id: resizeHandle
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.SplitHCursor
                property real startX: 0
                property real startWidth: 0

                onPressed: function(mouse) {
                    startX = mapToItem(root, mouse.x, mouse.y).x
                    startWidth = listPanel.width
                }
                onPositionChanged: function(mouse) {
                    if (pressed) {
                        const proposedWidth = startWidth + mapToItem(root, mouse.x, mouse.y).x - startX
                        const boundedWidth = Math.max(root.minimumToolListWidth,
                            Math.min(root.maximumToolListWidth, Math.round(proposedWidth)))
                        // Keep the content laid out at its expanded width while dragging narrower.
                        if (boundedWidth > root.expandedToolListWidth)
                            root.expandedToolListWidth = boundedWidth
                        root.resizedToolListWidth = boundedWidth
                    }
                }
            }
        }

        Loader {
            Layout.fillWidth: true
            Layout.fillHeight: true
            sourceComponent: dedicatedWorkspace
        }
    }

    Component {
        id: dedicatedWorkspace
        Item {
            anchors.fill: parent

            CommandWorkspace {
                anchors.fill: parent
                visible: root.selectedPresetCommand === "scrcpy"
                controller: root.controller
                parentWindow: root.parentWindow
                parameterValues: root.parameterValues
                androidController: root.androidBackend
                scrcpySelected: true
                actionsInTitleBar: root.actionsInTitleBar
                overlaysVisible: root.overlaysVisible
            }

            PresetWorkspace {
                anchors.fill: parent
                visible: root.selectedPresetCommand !== "scrcpy"
                toolController: root.controller
                utilities: root.presetUtilities
                androidBackend: root.androidBackend
                jiraFeishuBackend: root.jiraFeishuBackend
                videoBackend: root.videoBackend
                shortcutsEnabled: !root.overlaysVisible
                compact: root.compact
                actionsInTitleBar: root.actionsInTitleBar
            }
        }
    }
}

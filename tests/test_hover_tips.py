import pytest
from PySide6.QtCore import QObject, QPoint, Qt, QUrl
from PySide6.QtGui import QFontDatabase, QWindow
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickItem, QQuickWindow
from PySide6.QtTest import QTest

from poptools.paths import package_root, resource_path


@pytest.mark.gui
@pytest.mark.parametrize(("sideways", "x", "y", "forward"), [
    (True, 120, 80, True),
    (True, 230, 80, False),
    (False, 120, 80, False),
    (False, 120, 5, True),
])
def test_hover_tips_reveal_from_the_adjacent_edge(qapp, qtbot, sideways, x, y, forward):
    engine = QQmlEngine()
    component = QQmlComponent(engine)
    base_url = QUrl.fromLocalFile(str(package_root() / "ui" / "qml" / "HoverTipsHarness.qml"))
    component.setData(
        b"""
import QtQuick
import QtQuick.Controls
import "components"

ApplicationWindow {
    width: 320
    height: 180
    visible: true

    Rectangle {
        objectName: "tipAnchor"
        x: 120
        y: 80
        width: 80
        height: 40
        clip: true

        HoverTips {
            objectName: "hoverTips"
            text: "Custom tip"
            background: Rectangle {
                objectName: "tipBackground"
                anchors.fill: parent
                color: "#2865B5"
            }
            foreground: Rectangle {
                anchors.centerIn: parent
                width: 10; height: 10; color: "#FFFFFF"
            }
        }
    }
}
""",
        base_url,
    )

    window = component.create()
    assert isinstance(window, QWindow), [error.toString() for error in component.errors()]
    assert QTest.qWaitForWindowExposed(window)
    QTest.qWait(20)

    tips = window.findChild(QObject, "hoverTips")
    anchor = window.findChild(QQuickItem, "tipAnchor")
    anchor.setPosition(QPoint(x, y))
    assert tips is not None
    tips.setProperty("expansionDirection", Qt.Horizontal.value if sideways else Qt.Vertical.value)
    background = tips.findChild(QQuickItem, "tipBackground")
    assert (background.width(), background.height()) == (anchor.width(), anchor.height())
    tips.setProperty("hovered", True)
    viewport = tips.findChild(QQuickItem, "hoverTipReveal")
    qtbot.waitUntil(lambda: 0 < tips.property("reveal") < 1)
    if sideways:
        assert background.width() == pytest.approx(anchor.width() + viewport.width())
        assert background.height() == anchor.height()
    else:
        assert background.height() == pytest.approx(anchor.height() + viewport.height())
    qtbot.waitUntil(lambda: tips.property("opened") is True, timeout=1000)
    assert tips.property("text") == "Custom tip"
    assert tips.property("opensForward") is forward
    if sideways:
        assert viewport.x() == (anchor.width() if forward else -viewport.width())
    else:
        assert viewport.y() == (anchor.height() if forward else -viewport.height())
    frame = window.grabWindow()
    dpr = frame.devicePixelRatio()
    for item, px, py in [(anchor, 5, 5), (viewport, 5, 5)]:
        point = item.mapToItem(window.contentItem(), px, py)
        assert frame.pixelColor(round(point.x() * dpr), round(point.y() * dpr)).name() == "#2865b5"
    point = anchor.mapToItem(window.contentItem(), anchor.width() / 2, anchor.height() / 2)
    assert frame.pixelColor(round(point.x() * dpr), round(point.y() * dpr)).name() == "#ffffff"
    tips.setProperty("hovered", False)
    qtbot.waitUntil(lambda: tips.property("reveal") == 0)
    assert (background.width(), background.height()) == (anchor.width(), anchor.height())

    window.close()
    window.deleteLater()


@pytest.mark.gui
@pytest.mark.parametrize("control_name", ["primaryButton", "nativeButton", "passiveLabel"])
def test_shared_hover_tip_matches_nav_click_and_reentry(qapp, qtbot, control_name):
    engine = QQmlEngine()
    component = QQmlComponent(engine)
    component.setData(b"""
import QtQuick
import QtQuick.Controls
import "components"

ApplicationWindow {
    id: host
    width: 360; height: 230; visible: true
    property int clicks: 0
    PrimaryButton {
        objectName: "primaryButton"
        x: 60; y: 100; width: 50; height: 40
        compact: true
        text: "Primary tip"
        onClicked: ++host.clicks
    }
    Button {
        objectName: "nativeButton"
        x: 180; y: 100; width: 50; height: 40
        hoverEnabled: true
        onClicked: ++host.clicks
        background: HoverTips {
            hovered: parent.hovered
            activationSource: parent
            text: "Native tip"
        }
    }
    Item {
        objectName: "passiveLabel"
        x: 270; y: 100; width: 50; height: 40
        HoverTips {
            hovered: labelHover.hovered
            text: "Label tip"
            HoverHandler { id: labelHover }
        }
    }
}
""", QUrl.fromLocalFile(str(package_root() / "ui/qml/SharedHoverHarness.qml")))
    window = component.create()
    try:
        assert isinstance(window, QQuickWindow), [error.toString() for error in component.errors()]
        assert QTest.qWaitForWindowExposed(window)
        control = window.findChild(QQuickItem, control_name)
        tip = next(item for item in control.childItems() if item.property("canShow") is not None)
        point = control.mapToItem(window.contentItem(), control.boundingRect().center()).toPoint()
        outside = QPoint(330, 205)
        clicks_per_activation = int(control_name != "passiveLabel")

        QTest.mouseMove(window, point)
        qtbot.wait(250)
        QTest.mouseClick(window, Qt.LeftButton, pos=point)
        assert window.property("clicks") == clicks_per_activation
        qtbot.wait(1100)
        assert tip.property("reveal") == 0

        QTest.mouseMove(window, outside)
        QTest.mouseMove(window, point)
        qtbot.wait(600)
        assert tip.property("reveal") == 0
        QTest.mouseMove(window, point + QPoint(3, 0))
        qtbot.waitUntil(lambda: tip.property("opened"), timeout=800)
        QTest.mouseClick(window, Qt.LeftButton, pos=point)
        assert window.property("clicks") == 2 * clicks_per_activation
        assert tip.property("reveal") == 0
        qtbot.wait(1100)
        assert tip.property("reveal") == 0

        QTest.mouseMove(window, outside)
        QTest.mouseMove(window, point)
        qtbot.waitUntil(lambda: tip.property("opened"))
        viewport = tip.findChild(QQuickItem, "hoverTipReveal")
        extension = viewport.mapToItem(
            window.contentItem(), viewport.boundingRect().center()).toPoint()
        QTest.mouseMove(window, extension)
        qtbot.waitUntil(lambda: tip.property("reveal") == 0)
    finally:
        if window:
            window.close()
            window.deleteLater()


@pytest.mark.gui
@pytest.mark.parametrize("glyph", ["terminal", "code", "widgets", "settings", "system_update"])
def test_compact_nav_hover_extends_icon_background_without_resizing_layout(qapp, qtbot, glyph):
    assert QFontDatabase.addApplicationFont(
        str(resource_path("fonts", "MaterialIconsRound-Regular.otf"))) >= 0
    engine = QQmlEngine()
    component = QQmlComponent(engine)
    component.setData(b"""
import QtQuick
import QtQuick.Layouts
import "components"

Window {
    width: 320; height: 140; visible: true
    RowLayout {
        anchors.fill: parent
        spacing: 0
        NavItem {
            objectName: "navItem"
            Layout.preferredWidth: 40
            Layout.alignment: Qt.AlignTop
            compact: true
            label: "Settings"
            shortcutText: "Alt+4"
            iconName: ""
            z: 1
        }
        Item {
            objectName: "workspace"
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }
}
""", QUrl.fromLocalFile(str(package_root() / "ui/qml/NavHoverHarness.qml")))
    window = component.create()
    try:
        assert isinstance(window, QQuickWindow), [error.toString() for error in component.errors()]
        assert QTest.qWaitForWindowExposed(window)
        nav = window.findChild(QQuickItem, "navItem")
        nav.setProperty("iconName", glyph)
        workspace = window.findChild(QQuickItem, "workspace")
        background = nav.findChild(QQuickItem, "navItemBackground")
        label = nav.findChild(QQuickItem, "navItemHoverLabel")
        QTest.mouseMove(window, QPoint(260, 90))
        qtbot.waitUntil(lambda: not label.isVisible())
        initial_width = background.width()
        workspace_bounds = (workspace.x(), workspace.width())

        def icon_is_drawn():
            image = window.grabWindow()
            dpr = image.devicePixelRatio()
            center = nav.mapToItem(window.contentItem(), nav.boundingRect().center())
            pixels = (
                image.pixelColor(x, y)
                for x in range(round((center.x() - 9) * dpr), round((center.x() + 9) * dpr))
                for y in range(round((center.y() - 9) * dpr), round((center.y() + 9) * dpr))
            )
            return sum(color.lightness() < 150 for color in pixels) >= 8

        QTest.mouseMove(window, QPoint(20, 20))
        qtbot.waitUntil(lambda: background.property("color").alpha() == 255)
        assert icon_is_drawn()
        qtbot.wait(600)
        assert not label.isVisible()
        qtbot.waitUntil(lambda: 0 < label.width() < label.implicitWidth() - 0.1)
        assert icon_is_drawn()
        qtbot.waitUntil(lambda: label.width() >= label.implicitWidth() - 0.1)
        assert icon_is_drawn()
        assert label.isVisible()
        assert label.parentItem() is background
        assert label.property("text") == "Settings (Alt+4)"
        assert background.property("color").alpha() == 255
        assert background.width() > nav.width() == 40
        assert (workspace.x(), workspace.width()) == workspace_bounds

        QTest.mouseClick(window, Qt.MouseButton.LeftButton, pos=QPoint(20, 20))
        assert not label.isVisible()
        qtbot.wait(1100)
        assert not label.isVisible()
        QTest.mouseMove(window, QPoint(260, 90))
        QTest.mouseMove(window, QPoint(20, 20))
        qtbot.wait(600)
        assert not label.isVisible()
        qtbot.waitUntil(label.isVisible)

        QTest.mouseMove(window, QPoint(260, 90))
        qtbot.waitUntil(lambda: background.width() == initial_width)
        assert not label.isVisible()
        assert background.property("color").alpha() == 0
    finally:
        if window:
            window.close()
            window.deleteLater()

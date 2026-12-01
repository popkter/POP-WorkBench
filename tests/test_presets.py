import pytest
from PySide6.QtCore import QMetaObject, QObject, QPoint, Qt
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest

from poptools.domain.models import ToolDefinition, ToolOrigin, ToolSection
from poptools.infrastructure.json_tool_repository import JsonToolRepository
from poptools.infrastructure.tool_registry import ToolRegistry
from poptools.paths import AppPaths, resource_path
from poptools.viewmodels.tool_list_model import ToolListModel
from test_floating_launcher import launcher as launcher
from test_zio_theme import zio_app as zio_app


def test_only_retained_presets_are_registered(tmp_path):
    registry = ToolRegistry(resource_path("tools"), JsonToolRepository(AppPaths(tmp_path)))

    presets = registry.for_section(ToolSection.PRESET)
    assert {tool.id: tool.executor.command for tool in presets} == {
        "preset.android.scrcpy": "scrcpy",
        "preset.android.recording": "recording",
        "preset.colors": "colors",
        "preset.video_preview": "video_preview",
    }


@pytest.mark.parametrize("tool_id", ["preset.android.input_text", "preset.jira_feishu"])
def test_removed_or_hidden_preset_override_does_not_restore_tool(tmp_path, tool_id):
    repository = JsonToolRepository(AppPaths(tmp_path))
    registry = ToolRegistry(resource_path("tools"), repository)
    removed = ToolDefinition.model_validate({
        "id": tool_id,
        "title": "Legacy preset",
        "origin": "override",
        "section": "preset",
        "executor": {"kind": "python", "command": "removed-runner.py"},
    })
    repository.save_tool(removed)
    retained = registry.get("preset.colors").model_copy(
        update={"title": "Local palette", "origin": ToolOrigin.OVERRIDE}
    )
    repository.save_tool(retained)
    custom = registry.create_custom(
        title="My script", description="", kind="powershell", command="echo hello",
    )

    restarted = ToolRegistry(resource_path("tools"), repository)

    assert restarted.get(removed.id) is None
    assert restarted.get(retained.id).title == "Local palette"
    assert restarted.get(custom.id) == custom
    assert len(restarted.for_section(ToolSection.PRESET)) == 4


def test_keyboard_navigation_respects_search_and_kind_filters(tmp_path):
    registry = ToolRegistry(resource_path("tools"), JsonToolRepository(AppPaths(tmp_path)))
    tools = registry.for_section(ToolSection.PRESET)
    model = ToolListModel()
    model.set_tools(tools, selected_id=tools[0].id)

    assert model.adjacentToolId(-1, "all") == tools[0].id
    assert model.adjacentToolId(1, "all") == tools[1].id
    model.set_filter(tools[-1].title)
    assert model.adjacentToolId(1, "all") == tools[-1].id
    assert model.adjacentToolId(1, "not-an-executor") == ""
    model.set_filter("no script matches this query")
    assert model.adjacentToolId(-1, "all") == ""


@pytest.mark.gui
def test_glass_preset_tip_stays_open_while_pointer_moves_inside_video_icon(zio_app, qtbot):
    window, _, backend, settings, _, warnings = zio_app
    settings.saveThemeMode("light")
    settings.saveThemeStyle("glass")
    window.showNormal()
    assert QMetaObject.invokeMethod(window, "openPresetFunctionsPage")
    backend.selectTool("preset.video_preview")
    tool_list = window.findChild(QQuickItem, "presetToolList")

    def video_row():
        return next((item for item in tool_list.property("contentItem").childItems()
                     if item.property("toolId") == "preset.video_preview"), None)

    qtbot.waitUntil(lambda: video_row() is not None and video_row().isVisible())
    row = video_row()
    tip = row.findChild(QQuickItem, "presetRowHoverTip")
    point = row.mapToItem(window.contentItem(), row.boundingRect().center()).toPoint()
    sample = row.mapToItem(window.contentItem(), row.width() + 34, 6)

    def sample_background():
        frame = window.grabWindow()
        dpr = frame.devicePixelRatio()
        return frame.pixelColor(round(sample.x() * dpr), round(sample.y() * dpr))

    QTest.mouseMove(window, point + QPoint(0, 75))
    collapsed_pixel = sample_background()
    QTest.mouseMove(window, point)
    qtbot.waitUntil(lambda: tip.property("opened"))
    assert sample_background() != collapsed_pixel

    for offset in (-4, 3, 0):
        QTest.mouseMove(window, point + QPoint(offset, 1))
        qtbot.wait(30)
        assert tip.property("opened")
    QTest.mouseClick(window, Qt.MouseButton.LeftButton, pos=point)
    assert tip.property("reveal") == 0
    qtbot.wait(1100)
    assert tip.property("reveal") == 0
    assert not warnings, warnings


@pytest.mark.gui
def test_preset_list_clips_row_content_without_moving_icons(zio_app, qtbot):
    window, _, backend, _, _, warnings = zio_app
    window.showNormal()
    assert QMetaObject.invokeMethod(window, "openPresetFunctionsPage")
    backend.selectTool("preset.android.recording")
    panel = window.findChild(QObject, "presetListPanel")
    divider = window.findChild(QObject, "presetListDivider")
    grip = window.findChild(QObject, "presetListGrip")
    tool_list = window.findChild(QObject, "presetToolList")
    qtbot.waitUntil(lambda: panel.isVisible() and panel.width() == 78)

    def window_center(item):
        return item.mapToItem(window.contentItem(), item.boundingRect().center()).toPoint()

    def drag_to(target_x):
        start = window_center(divider)
        end = QPoint(target_x, start.y())
        QTest.mousePress(window, Qt.MouseButton.LeftButton, pos=start)
        QTest.mouseMove(window, end)
        assert grip.isVisible()
        QTest.mouseRelease(window, Qt.MouseButton.LeftButton, pos=end)

    def color_row():
        return next((
            item for item in tool_list.property("contentItem").childItems()
            if item.property("toolId") == "preset.colors"
        ), None)

    qtbot.waitUntil(lambda: color_row() is not None)
    row = color_row()
    viewport = row.findChild(QQuickItem, "presetRowContentViewport")
    icon = next(
        item for item in viewport.findChildren(QQuickItem)
        if item.property("icon") == row.property("iconName")
    ).parentItem()
    label = next(
        item for item in viewport.findChildren(QQuickItem)
        if item.property("text") == row.property("title")
    )
    collapsed_label_bounds = label.mapRectToItem(viewport, label.boundingRect())
    assert not viewport.boundingRect().intersects(collapsed_label_bounds)
    tip = row.findChild(QObject, "presetRowHoverTip")
    QTest.mouseMove(window, window_center(row))
    qtbot.waitUntil(lambda: tip.property("opened"))
    assert tip.property("text") == row.property("title")
    extended_surface = tip.findChild(QQuickItem, "hoverTipSurface")
    tip_viewport = tip.findChild(QQuickItem, "hoverTipReveal")
    assert tip_viewport.x() == row.width()
    assert extended_surface.width() == pytest.approx(row.width() + tip_viewport.width())
    assert extended_surface.height() == row.height()
    assert panel.width() == 78
    QTest.mouseClick(window, Qt.MouseButton.LeftButton, pos=window_center(row))
    qtbot.waitUntil(lambda: backend.selectedTool["id"] == "preset.colors")
    QTest.mouseMove(window, window_center(divider))
    qtbot.waitUntil(lambda: tip.property("reveal") == 0)

    drag_to(window.width() - 20)
    qtbot.waitUntil(lambda: panel.width() >= 250)
    initial_width = panel.width()
    original_x = window_center(divider).x()
    icon_bounds = icon.mapRectToItem(viewport, icon.boundingRect())
    icon_position = window_center(icon)
    label_bounds = label.mapRectToItem(viewport, label.boundingRect())
    content = viewport.childItems()[0]
    content_bounds = content.mapRectToItem(row, content.boundingRect())
    assert content_bounds.left() == content_bounds.top() == 8
    assert row.width() - content_bounds.right() == row.height() - content_bounds.bottom() == 8
    assert viewport.clip()
    assert viewport.boundingRect().contains(label_bounds)

    intermediate_width = 98
    drag_to(original_x - (initial_width - intermediate_width))
    qtbot.waitUntil(lambda: panel.width() == intermediate_width)
    assert viewport.boundingRect().intersects(label_bounds)
    assert not viewport.boundingRect().contains(label_bounds)
    assert label.mapRectToItem(viewport, label.boundingRect()) == label_bounds
    assert window_center(icon) == icon_position

    drag_to(10)
    qtbot.waitUntil(lambda: viewport.width() == icon.width())
    assert viewport.boundingRect().contains(icon_bounds)
    compact_icon_bounds = icon.mapRectToItem(row, icon.boundingRect())
    assert compact_icon_bounds.left() == compact_icon_bounds.top() == 8
    assert row.width() - compact_icon_bounds.right() == 8
    assert row.height() - compact_icon_bounds.bottom() == 8
    assert not viewport.boundingRect().intersects(label_bounds)
    assert icon.mapRectToItem(viewport, icon.boundingRect()) == icon_bounds
    assert window_center(icon) == icon_position
    backend.selectTool("preset.android.recording")
    QTest.mouseClick(window, Qt.MouseButton.LeftButton, pos=window_center(row))
    qtbot.waitUntil(lambda: backend.selectedTool["id"] == "preset.colors")

    drag_to(original_x)
    qtbot.waitUntil(lambda: panel.width() == initial_width)
    assert viewport.boundingRect().contains(label.mapRectToItem(viewport, label.boundingRect()))
    assert window_center(icon) == icon_position
    assert not warnings, warnings


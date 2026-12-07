import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "Logic.js" as Logic

// Shelf: live thumbnails of the windows Omarchy minimized (SUPER+M), on the
// focused monitor. Click one, or pick it with the keyboard and press Enter, to
// bring it back to the workspace in front of you.
Item {
  id: root

  // Set by the shell's plugin loader; Shelf doesn't use them.
  property var shell: null
  property var manifest: null

  property bool opened: false
  property string screenName: ""
  property int selected: 0

  readonly property int maxCols: 4
  readonly property real tileW: Style.space(320)
  readonly property real tileH: Style.space(200)

  // Recomputed while open, so a window minimized or closed meanwhile shows up
  // or goes away.
  readonly property var windows: {
    if (!opened) return []
    var list = Hyprland.toplevels.values
    var input = []
    for (var i = 0; i < list.length; i++)
      input.push({ ipc: list[i].lastIpcObject, wayland: list[i].wayland })
    return Logic.minimizedWindows(input)
  }
  readonly property int cols: Logic.columnsFor(windows.length, maxCols)
  onWindowsChanged: if (selected >= windows.length) selected = Math.max(0, windows.length - 1)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // Called by the shell for `omarchy-shell shell summon|toggle <id>`.
  function open() {
    if (opened) return
    Hyprland.refreshToplevels()
    Hyprland.refreshMonitors()
    var monitor = Hyprland.focusedMonitor
    screenName = monitor ? monitor.name : ""
    selected = 0
    opened = true
  }

  function close() {
    opened = false
  }

  function toggle() {
    if (opened) close()
    else open()
  }

  function restore(index) {
    var w = windows[index]
    var monitor = Hyprland.focusedMonitor
    var workspace = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
    close()
    if (!w) return
    var dispatches = Logic.restoreDispatches(w.address, workspace)
    for (var i = 0; i < dispatches.length; i++) Hyprland.dispatch(dispatches[i])
  }

  PanelWindow {
    id: panel

    visible: root.opened
    screen: {
      var list = Quickshell.screens
      for (var i = 0; i < list.length; i++)
        if (list[i].name === root.screenName) return list[i]
      return list.length ? list[0] : null
    }
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "shelf"
    WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Clicking outside the card closes the shelf.
    Rectangle {
      anchors.fill: parent
      color: Commons.Color.menu.scrim
      MouseArea {
        anchors.fill: parent
        onClicked: root.close()
      }
    }

    Rectangle {
      id: card
      anchors.centerIn: parent
      width: content.implicitWidth + Style.space(32)
      height: content.implicitHeight + Style.space(32)
      radius: Style.space(12)
      color: Commons.Color.popups.background
      border.color: Commons.Color.popups.border
      border.width: 2

      // Swallow clicks so they don't reach the scrim.
      MouseArea { anchors.fill: parent }

      focus: root.opened
      Keys.onPressed: function(event) {
        var key = event.key
        var dir = ""
        if (key === Qt.Key_Escape) { root.close(); event.accepted = true; return }
        if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
          root.restore(root.selected); event.accepted = true; return
        }
        if (key >= Qt.Key_1 && key <= Qt.Key_9) {
          var n = key - Qt.Key_1
          if (n < root.windows.length) root.restore(n)
          event.accepted = true
          return
        }
        if (key === Qt.Key_Left || key === Qt.Key_H) dir = Commons.I18n.rightToLeft ? "right" : "left"
        else if (key === Qt.Key_Right || key === Qt.Key_L) dir = Commons.I18n.rightToLeft ? "left" : "right"
        else if (key === Qt.Key_Up || key === Qt.Key_K) dir = "up"
        else if (key === Qt.Key_Down || key === Qt.Key_J) dir = "down"
        else if (key === Qt.Key_Tab) dir = "next"
        else if (key === Qt.Key_Backtab) dir = "prev"
        if (dir) {
          root.selected = Logic.moveSelection(root.selected, dir, root.windows.length, root.cols)
          event.accepted = true
        }
      }

      Column {
        id: content
        anchors.centerIn: parent
        spacing: Style.space(12)

        Text {
          textFormat: Text.PlainText
          text: strings.t("title")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.heading
          font.bold: true
        }

        Text {
          visible: root.windows.length === 0
          textFormat: Text.PlainText
          text: strings.t("empty")
          color: Commons.Color.popups.text
          opacity: 0.7
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Grid {
          visible: root.windows.length > 0
          columns: root.cols
          spacing: Style.space(12)
          layoutDirection: Commons.I18n.rightToLeft ? Qt.RightToLeft : Qt.LeftToRight

          Repeater {
            model: root.windows

            Rectangle {
              id: tile
              required property var modelData
              required property int index
              readonly property bool isSelected: index === root.selected
              readonly property var box: Logic.fitBox(modelData.width, modelData.height, root.tileW, root.tileH)

              width: root.tileW + Style.space(12)
              height: root.tileH + label.height + Style.space(20)
              radius: Style.space(8)
              color: isSelected ? Commons.Color.menu.selectedBackground : "transparent"
              border.color: isSelected ? Commons.Color.menu.selectedText : "transparent"
              border.width: 2

              ScreencopyView {
                id: capture
                x: (parent.width - width) / 2
                y: Style.space(6) + (root.tileH - height) / 2
                width: tile.box.w
                height: tile.box.h
                captureSource: root.opened ? tile.modelData.toplevel : null
                // Hyprland redraws a window on a hidden workspace only while
                // something captures it, so keep the capture live while open.
                live: root.opened
                paintCursor: false
              }

              Text {
                id: label
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Style.space(6)
                width: parent.width - Style.space(12)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: (tile.index < 9 ? (tile.index + 1) + "  " : "") + (tile.modelData.title || tile.modelData.appClass)
                color: tile.isSelected ? Commons.Color.menu.selectedText : Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }

              MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.selected = tile.index
                onClicked: root.restore(tile.index)
              }
            }
          }
        }

        Text {
          textFormat: Text.PlainText
          text: strings.t("hint")
          color: Commons.Color.popups.text
          opacity: 0.6
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }
    }
  }

  // Hyprland bind: hl.dsp.global("shelf:toggle").
  GlobalShortcut {
    appid: "shelf"
    name: "toggle"
    description: "Toggle the Shelf of minimized windows"
    onPressed: root.toggle()
  }

  // omarchy-shell shelf <fn>: toggle, open, close, isOpen, debug.
  IpcHandler {
    target: "shelf"

    function toggle(): void { root.toggle() }
    function open(): void { root.open() }
    function close(): void { root.close() }
    function isOpen(): bool { return root.opened }
    function debug(): string {
      var out = []
      for (var i = 0; i < root.windows.length; i++) {
        var w = root.windows[i]
        out.push({ address: w.address, appClass: w.appClass, size: [w.width, w.height], hasToplevel: !!w.toplevel })
      }
      return JSON.stringify({ opened: root.opened, screen: root.screenName, selected: root.selected, windows: out })
    }
  }
}

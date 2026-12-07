import QtQuick
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Logic.js" as Logic

// Shelf: live thumbnails of the windows Omarchy minimized (SUPER+M). Click one,
// or pick it with the arrow keys and press Enter, to bring it back to the
// workspace in front of you. Built like Omarchy's Emojis overlay.
Item {
  id: root

  // Set by the shell's plugin loader.
  property var shell: null
  property var manifest: null

  property bool opened: false
  property int selected: 0

  readonly property int gap: Style.spacing.lg
  // Each tile's thumbnail box, shrunk when the grid wouldn't fit the screen.
  readonly property real tileW: Style.space(320) * fitScale
  readonly property real tileH: Style.space(200) * fitScale
  readonly property real fitScale: {
    var rows = Math.ceil(windows.length / cols) || 1
    var availW = panel.width - Style.gapsOut * 2 - Style.spacing.panelPadding * 2
    var availH = panel.height * 0.8
    return Math.min(1, availW / (cols * (Style.space(320) + gap * 2)), availH / (rows * (Style.space(200) + Style.space(60))))
  }

  // Hyprland's window list as of the last refresh, filtered to minimized ones.
  readonly property var windows: {
    if (!opened) return []
    var list = Hyprland.toplevels.values
    var input = []
    for (var i = 0; i < list.length; i++)
      input.push({ ipc: list[i].lastIpcObject, wayland: list[i].wayland })
    return Logic.minimizedWindows(input)
  }
  readonly property int cols: Logic.columnsFor(windows.length, 4)
  onWindowsChanged: if (selected >= windows.length) selected = Math.max(0, windows.length - 1)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // The shell calls open() and close() for `{ panel = "<id>" }` binds and
  // `omarchy-shell shell toggle <id>`.
  function open(payloadJson) {
    Hyprland.refreshToplevels()
    selected = 0
    opened = true
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() {
    opened = false
  }

  // Closing from inside the overlay also tells the shell, so it can unload it.
  function dismiss() {
    opened = false
    if (shell && typeof shell.hide === "function")
      shell.hide((manifest && manifest.id) || "io.github.douglas.shelf")
  }

  // Bring a window back to the focused monitor's workspace, as the dock does.
  function restore(index) {
    var w = windows[index]
    var monitor = Hyprland.focusedMonitor
    var workspace = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
    dismiss()
    if (!w) return
    var dispatches = Logic.restoreDispatches(w.address, workspace)
    for (var i = 0; i < dispatches.length; i++) Hyprland.dispatch(dispatches[i])
  }

  // Every label shows window titles or the plugin's own strings: never markup.
  component PlainText: Text {
    textFormat: Text.PlainText
    color: Commons.Color.menu.text
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.body
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "shelf"

    Rectangle {
      anchors.fill: parent
      color: Commons.Color.menu.scrim
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    BorderSurface {
      id: card
      anchors.centerIn: parent
      width: content.implicitWidth + contentLeftInset + contentRightInset
      height: content.implicitHeight + contentTopInset + contentBottomInset
      radius: Style.cornerRadius
      color: Commons.Color.menu.background
      borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Math.max(1, Style.space(2)))
      padding: Style.spacing.panelPadding

      // Clicks on the card stay on the card instead of closing the overlay.
      MouseArea { anchors.fill: parent }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.onPressed: function(event) {
          var key = Util.readingKey(event)
          var direction = key === Qt.Key_Left ? "left"
            : key === Qt.Key_Right ? "right"
            : key === Qt.Key_Up ? "up"
            : key === Qt.Key_Down ? "down" : ""
          if (key === Qt.Key_Escape) {
            root.dismiss()
          } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            root.restore(root.selected)
          } else if (key >= Qt.Key_1 && key <= Qt.Key_9) {
            root.restore(key - Qt.Key_1)
          } else if (direction) {
            root.selected = Logic.moveSelection(root.selected, direction, root.windows.length, root.cols)
          } else {
            return
          }
          event.accepted = true
        }
      }

      Column {
        id: content
        x: card.contentLeftInset
        y: card.contentTopInset
        spacing: root.gap

        PlainText {
          text: strings.t("title")
          font.pixelSize: Style.font.heading
          font.bold: true
        }

        PlainText {
          visible: root.windows.length === 0
          text: strings.t("empty")
          opacity: 0.7
        }

        Grid {
          visible: root.windows.length > 0
          columns: root.cols
          spacing: root.gap
          layoutDirection: Commons.I18n.rightToLeft ? Qt.RightToLeft : Qt.LeftToRight

          Repeater {
            model: root.windows

            Rectangle {
              id: tile
              required property var modelData
              required property int index
              readonly property bool isSelected: index === root.selected
              readonly property var box: Logic.fitBox(modelData.width, modelData.height, root.tileW, root.tileH)

              width: root.tileW + root.gap * 2
              height: root.tileH + label.height + root.gap * 3
              radius: Style.cornerRadius
              color: isSelected ? Commons.Color.menu.selectedBackground : "transparent"
              border.color: isSelected ? Commons.Color.menu.selectedText : "transparent"
              border.width: Math.max(1, Style.space(2))

              ScreencopyView {
                x: (parent.width - width) / 2
                y: root.gap + (root.tileH - height) / 2
                width: tile.box.w
                height: tile.box.h
                captureSource: tile.modelData.toplevel
                // Hyprland redraws a window on a hidden workspace only while
                // something captures it, so the capture stays live.
                live: true
                paintCursor: false
              }

              PlainText {
                id: label
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: root.gap
                width: parent.width - root.gap * 2
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: (tile.index < 9 ? (tile.index + 1) + "  " : "") + (tile.modelData.title || tile.modelData.appClass)
                color: tile.isSelected ? Commons.Color.menu.selectedText : Commons.Color.menu.text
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

        PlainText {
          text: strings.t("hint")
          opacity: 0.6
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}

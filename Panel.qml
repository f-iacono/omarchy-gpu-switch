import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

Panel {
  id: root
  moduleName: "azatropix.gpu-router"
  ipcTarget: "azatropix.gpu-router"
  manageIpc: false

  readonly property string helper: Quickshell.env("HOME") + "/.config/omarchy/plugins/azatropix.gpu-router/bin/omarchy-gpu-router"
  readonly property color foreground: bar ? bar.foreground : Color.foreground
  readonly property color gpuColor: nvidiaPower === "active" ? "#76b900" : Qt.darker(foreground, 1.35)
  property var assignments: []
  property string nvidiaPower: "unknown"
  property string message: ""
  property bool busy: false

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function refresh() {
    if (!statusProc.running) statusProc.running = true
  }

  function applyStatus(raw) {
    try {
      var data = JSON.parse(raw)
      assignments = data.assignments || []
      nvidiaPower = data.nvidiaPower || "unknown"
      message = ""
    } catch (error) {
      message = "Impossibile leggere lo stato: " + error
    }
  }

  function useIntegrated(desktopId) {
    if (busy) return
    actionProc.command = [helper, "set", desktopId, "integrated"]
    busy = true
    actionProc.running = true
  }

  function chooseApplication() {
    if (busy) return
    close()
    busy = true
    chooseProc.running = true
  }

  IpcHandler {
    target: root.ipcTarget
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function refresh(): string { root.refresh(); return "ok" }
    function status(): string { return root.nvidiaPower }
  }

  onOpenedChanged: if (opened) refresh()
  Component.onCompleted: refresh()

  Process {
    id: statusProc
    command: [root.helper, "status", "--json"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyStatus(text)
    }
  }

  Process {
    id: chooseProc
    command: [root.helper, "choose"]
    onExited: function(exitCode) {
      root.busy = false
      if (exitCode !== 0 && exitCode !== 130) root.message = "Selezione non riuscita"
      root.refresh()
    }
  }

  Process {
    id: actionProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (text.trim() !== "") root.message = text.trim()
    }
    onExited: function(exitCode) {
      root.busy = false
      if (exitCode !== 0) root.message = "Modifica non riuscita"
      root.refresh()
    }
  }

  Timer { interval: 5000; running: root.opened; repeat: true; onTriggered: root.refresh() }
  Timer { interval: 30000; running: true; repeat: true; onTriggered: root.refresh() }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    active: root.nvidiaPower === "active"
    iconComponent: Component {
      Item {
        Text {
          anchors.centerIn: parent
          text: "󰢮"
          color: root.gpuColor
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.subtitle
        }
      }
    }
    tooltipText: "GPU Router: integrata predefinita · " + root.assignments.length
      + " eccezioni NVIDIA\nRTX: "
      + (root.nvidiaPower === "active" ? "attiva" : root.nvidiaPower === "suspended" ? "sospesa" : "stato sconosciuto")
    onPressed: root.toggle()
  }

  PopupCard {
    id: popup
    anchorItem: button
    bar: root.bar
    owner: root
    open: root.opened
    contentWidth: popup.fittedContentWidth(Style.space(330))
    contentHeight: popup.fittedContentHeight(content.implicitHeight)

    Column {
      id: content
      anchors.fill: parent
      spacing: Style.space(10)

      Item {
        width: parent.width
        height: Math.max(title.implicitHeight, power.implicitHeight)

        Text {
          id: title
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          text: "GPU Router"
          color: root.foreground
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }

        Text {
          id: power
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          text: root.nvidiaPower === "active" ? "RTX attiva" : root.nvidiaPower === "suspended" ? "RTX sospesa" : "RTX —"
          color: root.gpuColor
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.bodySmall
          font.bold: true
        }
      }

      Text {
        width: parent.width
        text: "La GPU AMD integrata è il valore predefinito. Queste applicazioni sono eccezioni NVIDIA:"
        color: Qt.darker(root.foreground, 1.2)
        font.family: root.bar.fontFamily
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.WordWrap
      }

      PanelSeparator { foreground: root.foreground }

      Text {
        width: parent.width
        visible: root.assignments.length === 0
        text: "Nessuna eccezione NVIDIA"
        color: Qt.darker(root.foreground, 1.3)
        font.family: root.bar.fontFamily
        font.pixelSize: Style.font.bodySmall
      }

      Repeater {
        model: root.assignments

        Item {
          required property var modelData
          width: content.width
          height: Math.max(appInfo.implicitHeight, integratedButton.implicitHeight)

          Column {
            id: appInfo
            anchors.left: parent.left
            anchors.right: integratedButton.left
            anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              width: parent.width
              text: modelData.name
              color: root.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.body
              font.bold: true
              elide: Text.ElideRight
            }

            Text {
              width: parent.width
              text: modelData.available ? "NVIDIA" : "NVIDIA · non installata"
              color: modelData.available ? "#76b900" : Qt.darker(root.foreground, 1.4)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
            }
          }

          Button {
            id: integratedButton
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "Integrata"
            iconText: "󰍹"
            foreground: root.foreground
            accent: Color.accent
            horizontalPadding: Style.spacing.controlPaddingX
            verticalPadding: Style.spacing.controlPaddingY
            bordered: true
            enabled: !root.busy
            opacity: enabled ? 1.0 : 0.5
            tooltipText: "Rimuovi l'eccezione NVIDIA"
            onClicked: root.useIntegrated(modelData.id)
          }
        }
      }

      Text {
        width: parent.width
        visible: root.message !== ""
        text: root.message
        color: Color.urgent
        font.family: root.bar.fontFamily
        font.pixelSize: Style.font.caption
        wrapMode: Text.WordWrap
      }

      PanelSeparator { foreground: root.foreground }

      Button {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "Aggiungi applicazione"
        iconText: "+"
        foreground: root.foreground
        accent: "#76b900"
        horizontalPadding: Style.spacing.controlPaddingX
        verticalPadding: Style.spacing.controlPaddingY
        bordered: true
        enabled: !root.busy
        opacity: enabled ? 1.0 : 0.5
        tooltipText: "Scegli un'applicazione da avviare sempre sulla NVIDIA"
        onClicked: root.chooseApplication()
      }
    }
  }
}

import QtQuick
import QtQuick.Particles
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons as Commons

// Full-screen snowfall on every display, on the layer-shell Overlay layer.
// Summoned by omarchy-launch-screensaver (the wrapper installed in
// ~/.local/bin) with {"idle": true} for the idle path or {"idle": false} for a
// manual run.
// Dismisses on any key, click, scroll, or real pointer movement. On the idle
// path it also follows the idle service's cycle, so input the overlay never
// sees (media keys, touchscreens), an app inhibitor, or a lock ends it too.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool shown: false
  property bool idleLaunch: true

  // One wind state for the whole plugin, so every monitor feels the same
  // gust at the same moment.
  property real windVx: 0

  readonly property string pluginId: manifest && manifest.id ? String(manifest.id) : "io.github.pillowbee.snowfall"

  readonly property string backgroundConfigPath: Quickshell.env("HOME") + "/.config/omarchy/snowfall-background"
  property string backgroundPath: ""
  readonly property string backgroundUrl: root.backgroundPath !== "" ? Qt.resolvedUrl(root.backgroundPath) : ""

  // Bounding box of every display in logical coordinates, used to span a
  // panorama image across the whole desktop instead of duplicating it.
  readonly property var desktopBounds: {
    var screens = Quickshell.screens || []
    var minX = Infinity
    var minY = Infinity
    var maxX = -Infinity
    var maxY = -Infinity
    for (var i = 0; i < screens.length; i++) {
      var s = screens[i]
      if (!s || s.width <= 0 || s.height <= 0) continue
      minX = Math.min(minX, s.x)
      minY = Math.min(minY, s.y)
      maxX = Math.max(maxX, s.x + s.width)
      maxY = Math.max(maxY, s.y + s.height)
    }
    if (!isFinite(minX)) return { x: 0, y: 0, width: 0, height: 0 }
    return { x: minX, y: minY, width: maxX - minX, height: maxY - minY }
  }

  FileView {
    id: backgroundFile
    path: root.backgroundConfigPath
    watchChanges: true
    printErrors: false
    onLoaded: root.backgroundPath = text().trim()
    onLoadFailed: root.backgroundPath = ""
    onFileChanged: reload()
  }

  function open(payloadJson) {
    var args = ({})
    if (payloadJson) {
      try { args = JSON.parse(payloadJson) || ({}) } catch (error) { args = ({}) }
    }
    root.idleLaunch = args.idle !== false
    root.shown = true
    root.resetWind()
    if (root.idleLaunch) idleWatch.restart()
    else idleWatch.stop()
  }

  function status() {
    return JSON.stringify({ shown: root.shown, idle: root.idleLaunch, screens: Quickshell.screens.length })
  }

  function close() {
    root.shown = false
    idleWatch.stop()
    nextGust.stop()
    gustAnimation.stop()
    root.windVx = 0
  }

  // Light, occasional gusts: ramp the horizontal velocity toward a random
  // target, hold it, then let it fall back to zero.
  function resetWind() {
    nextGust.stop()
    gustAnimation.stop()
    root.windVx = 0
    nextGust.interval = 4000 + Math.random() * 5000
    nextGust.restart()
  }

  function startGust() {
    if (!root.shown) return
    var direction = Math.random() < 0.5 ? -1 : 1
    var peak = direction * (14 + Math.random() * 66)
    rampIn.from = root.windVx
    rampIn.to = peak
    rampIn.duration = 1200 + Math.random() * 1000
    gustPause.duration = 8000 + Math.random() * 8000
    rampOut.from = peak
    rampOut.to = 0
    rampOut.duration = 1600 + Math.random() * 1000
    gustAnimation.restart()
  }

  function endGust() {
    root.windVx = 0
    var gap = 7000 + Math.random() * 11000
    nextGust.interval = gap
    if (root.shown) nextGust.restart()
  }

  function dismiss() {
    if (!root.shown) return
    root.close()
    if (root.shell && typeof root.shell.hide === "function") {
      var id = root.pluginId
      Qt.callLater(function() { root.shell.hide(id) })
    }
  }

  // Follows the idle service instead of a second idle protocol watcher.
  // The service starts this screensaver inside a cycle and cancels the cycle
  // when the user is back, so a false cycle means the snow should go away.
  Timer {
    id: idleWatch
    interval: 2000
    repeat: true
    onTriggered: if (!idleStatus.running) idleStatus.running = true
  }

  Timer {
    id: nextGust
    repeat: false
    onTriggered: root.startGust()
  }

  SequentialAnimation {
    id: gustAnimation
    NumberAnimation {
      id: rampIn
      target: root
      property: "windVx"
      easing.type: Easing.InOutSine
    }
    PauseAnimation { id: gustPause }
    NumberAnimation {
      id: rampOut
      target: root
      property: "windVx"
      easing.type: Easing.InOutSine
    }
    ScriptAction { script: root.endGust() }
  }

  Process {
    id: idleStatus
    command: ["omarchy-shell", "idle", "status"]
    stdout: SplitParser {
      onRead: function(line) {
        var status = null
        try { status = JSON.parse(String(line)) } catch (error) { return }
        if (!status) return
        if (status.inIdleCycle !== true || status.screensaverStarted !== true)
          root.dismiss()
      }
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: panel
      required property var modelData

      // A background whose aspect ratio matches the combined displays is
      // shown once across the desktop; narrower images repeat per monitor.
      readonly property bool spanBackground: {
        var imgW = backgroundImage.sourceSize.width
        var imgH = backgroundImage.sourceSize.height
        var deskW = root.desktopBounds.width
        var deskH = root.desktopBounds.height
        if (imgW <= 0 || imgH <= 0 || deskW <= 0 || deskH <= 0) return false
        return Math.abs(imgW / imgH - deskW / deskH) < 0.08 && imgW > width * 1.2
      }

      screen: modelData
      visible: root.shown
      anchors { top: true; bottom: true; left: true; right: true }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "org.omarchy.screensaver"

      Rectangle {
        anchors.fill: parent
        gradient: Gradient {
          GradientStop { position: 0.0; color: Qt.lighter(Commons.Color.background, 1.10) }
          GradientStop { position: 0.5; color: Commons.Color.background }
          GradientStop { position: 1.0; color: Qt.darker(Commons.Color.background, 1.15) }
        }
      }

      Item {
        id: backgroundClip
        anchors.fill: parent
        clip: true

        Image {
          id: backgroundImage
          source: root.backgroundUrl
          x: panel.spanBackground ? root.desktopBounds.x - modelData.x : 0
          y: panel.spanBackground ? root.desktopBounds.y - modelData.y : 0
          width: panel.spanBackground ? root.desktopBounds.width : parent.width
          height: panel.spanBackground ? root.desktopBounds.height : parent.height
          fillMode: panel.spanBackground ? Image.Stretch : Image.PreserveAspectCrop
          asynchronous: true
          cache: false
          smooth: true
          mipmap: true
          visible: status === Image.Ready
        }
      }

      // Keep the snow readable over bright photos.
      Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: 0.38
        visible: backgroundImage.status === Image.Ready
      }

      ParticleSystem {
        id: snow
        anchors.fill: parent
        running: root.shown
      }

      SnowflakeGroup {
        id: dendrite
        anchors.fill: parent
        particleSystem: snow
        groupName: "dendrite"
        flakeSource: Qt.resolvedUrl("flake.png")
        flakeColor: Commons.Color.foreground
        running: root.shown
        emitRate: 16
        burstCount: 80
        seedCount: 80
        flakeSize: 20
        flakeSizeVariation: 9
        fallSpeed: 40
        fallSpeedVariation: 28
        spinSpeed: 12
      }

      SnowflakeGroup {
        id: fern
        anchors.fill: parent
        particleSystem: snow
        groupName: "fern"
        flakeSource: Qt.resolvedUrl("flake-b.png")
        flakeColor: Commons.Color.foreground
        running: root.shown
        emitRate: 14
        burstCount: 68
        seedCount: 68
        flakeSize: 19
        flakeSizeVariation: 8
        fallSpeed: 38
        fallSpeedVariation: 24
        spinSpeed: 9
      }

      SnowflakeGroup {
        id: plate
        anchors.fill: parent
        particleSystem: snow
        groupName: "plate"
        flakeSource: Qt.resolvedUrl("flake-c.png")
        flakeColor: Commons.Color.foreground
        running: root.shown
        emitRate: 12
        burstCount: 60
        seedCount: 60
        flakeSize: 19
        flakeSizeVariation: 8
        fallSpeed: 44
        fallSpeedVariation: 26
        spinSpeed: 14
      }

      SnowflakeGroup {
        id: needle
        anchors.fill: parent
        particleSystem: snow
        groupName: "needle"
        flakeSource: Qt.resolvedUrl("flake-d.png")
        flakeColor: Commons.Color.foreground
        running: root.shown
        emitRate: 10
        burstCount: 48
        seedCount: 48
        flakeSize: 22
        flakeSizeVariation: 10
        fallSpeed: 34
        fallSpeedVariation: 22
        spinSpeed: 8
      }

      Turbulence {
        system: snow
        anchors.fill: parent
        strength: 16
      }

      Affector {
        system: snow
        onAffectParticles: function(particles, dt) {
          var target = root.windVx
          var k = Math.min(1, 2.5 * dt)
          var w = panel.width
          var margin = 40
          for (var i = 0; i < particles.length; i++) {
            var p = particles[i]
            p.vx += (target - p.vx) * k
            // Recycle flakes that the wind carries past a side edge just
            // outside the screen, so the upwind edge never empties.
            if (p.x < -margin) p.x += w + margin * 2
            else if (p.x > w + margin) p.x -= w + margin * 2
          }
        }
      }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.shown
        Keys.onPressed: function(event) {
          event.accepted = true
          root.dismiss()
        }
      }

      MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        cursorShape: Qt.BlankCursor

        property bool armed: false
        property real lastX: 0
        property real lastY: 0

        onContainsMouseChanged: {
          if (containsMouse) {
            armed = true
            lastX = mouseX
            lastY = mouseY
          } else {
            armed = false
          }
        }
        onPositionChanged: function(mouse) {
          if (!armed) {
            armed = true
            lastX = mouse.x
            lastY = mouse.y
            return
          }
          if (Math.abs(mouse.x - lastX) + Math.abs(mouse.y - lastY) >= 3)
            root.dismiss()
        }
        onPressed: function(mouse) { root.dismiss() }
        onWheel: function(wheel) { root.dismiss() }
      }

      function prepare() {
        if (!root.shown) return
        snow.reset()
        dendrite.burst()
        fern.burst()
        plate.burst()
        needle.burst()
        Qt.callLater(function() { keyCatcher.forceActiveFocus() })
      }

      Component.onCompleted: prepare()
      onVisibleChanged: if (visible) Qt.callLater(function() { keyCatcher.forceActiveFocus() })
      Connections {
        target: root
        function onShownChanged() { panel.prepare() }
      }
    }
  }
}

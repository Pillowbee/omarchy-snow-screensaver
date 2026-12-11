import QtQuick
import QtQuick.Particles

// One snowflake variety. Each group has its own emitter and painter in the
// shared ParticleSystem, so every particle keeps its own shape: the stellar
// dendrite, the fern dendrite, the sectored plate, and the needle star.
Item {
  id: root

  property var particleSystem: null
  property string groupName: "default"
  property url flakeSource: ""
  property color flakeColor: "white"
  property bool running: false

  property int emitRate: 4
  property int burstCount: 36
  property int seedCount: 30
  property real flakeSize: 22
  property real flakeSizeVariation: 14
  property real fallSpeed: 42
  property real fallSpeedVariation: 30
  property real spinSpeed: 12
  property real transparency: 0.9
  // Start emitting this many pixels above the screen so the top edge only
  // ever shows fully faded-in flakes.
  property int spawnAbove: 160

  // Continuous snow is born above the top edge, so flakes fall into view
  // instead of appearing over the picture.
  Emitter {
    id: fallEmitter
    system: root.particleSystem
    group: root.groupName
    x: 0
    y: -root.spawnAbove
    width: root.width
    height: root.spawnAbove
    shape: RectangleShape {}
    enabled: root.running
    emitRate: root.emitRate
    lifeSpan: 18000
    lifeSpanVariation: 6000
    size: root.flakeSize
    sizeVariation: root.flakeSizeVariation
    velocity: AngleDirection {
      angle: 90
      angleVariation: 20
      magnitude: root.fallSpeed
      magnitudeVariation: root.fallSpeedVariation
    }
    acceleration: PointDirection {
      y: 12
      yVariation: 8
    }
  }

  // One prefill burst at open, spread over the screen, so the first seconds
  // are not an empty sheet. It never emits continuously.
  Emitter {
    id: seedEmitter
    system: root.particleSystem
    group: root.groupName
    x: 0
    y: 0
    width: root.width
    height: root.height
    shape: RectangleShape {}
    enabled: root.running
    emitRate: 0
    lifeSpan: 18000
    lifeSpanVariation: 6000
    size: root.flakeSize
    sizeVariation: root.flakeSizeVariation
    velocity: AngleDirection {
      angle: 90
      angleVariation: 20
      magnitude: root.fallSpeed
      magnitudeVariation: root.fallSpeedVariation
    }
    acceleration: PointDirection {
      y: 12
      yVariation: 8
    }
  }

  ImageParticle {
    system: root.particleSystem
    groups: [root.groupName]
    source: root.flakeSource
    opacityTable: Qt.resolvedUrl("opacity.png")
    color: root.flakeColor
    alpha: root.transparency
    alphaVariation: 0.15
    rotationVariation: 360
    rotationVelocity: root.spinSpeed
    rotationVelocityVariation: 22
    entryEffect: ImageParticle.None
  }

  function burst() {
    fallEmitter.burst(root.burstCount)
    seedEmitter.burst(root.seedCount)
  }
}

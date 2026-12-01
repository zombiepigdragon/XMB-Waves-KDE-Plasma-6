// SPDX-License-Identifier: MIT
//
// The XMB scene: background gradient, wave ribbon and sparkles.
// Plain QtQuick (no Plasma dependencies) so it can also be previewed outside
// Plasma with dev/preview.qml.
//
// All per-frame work happens on the GPU; the only per-frame CPU input is
// `time`. When `time` stops changing nothing in the scene graph is dirty and
// Qt Quick stops rendering.

import QtQuick

import "Sky.js" as Sky

Item {
    id: scene

    // Animation time in seconds, wrapped by the driver to [0, loopSeconds).
    property real time: 0
    readonly property real loopSeconds: 7200

    property color colorStart: "#2b4f9a"
    property color colorEnd: "#0c1b3d"
    property real angle: 90

    property real amplitude: 1
    property real turbulence: 1
    property real waveAlpha: 0.7

    property bool sparklesVisible: true
    property real sparkleDensity: 0.75
    property real sparkleAlpha: 0.75

    // Grid subdivisions of the ribbon mesh along each axis.
    property int meshResolution: 96
    // MSAA for the ribbon. Costs an offscreen multisampled buffer, so it is
    // opt-in and the buffer is released as soon as it is turned off.
    property bool multisample: false

    ShaderEffect {
        id: background
        anchors.fill: parent
        blending: false

        readonly property var geo: Sky.gradientGeometry(scene.angle)
        property color colorStart: scene.colorStart
        property color colorEnd: scene.colorEnd
        property point direction: Qt.point(geo.dx, geo.dy)
        property real tMin: geo.tMin
        property real tSpan: geo.tSpan

        fragmentShader: Qt.resolvedUrl("../shaders/background.frag.qsb")
    }

    ShaderEffect {
        id: wave
        anchors.fill: parent
        blending: true
        cullMode: ShaderEffect.NoCulling
        mesh: GridMesh {
            resolution: Qt.size(scene.meshResolution, scene.meshResolution)
        }

        property real uTime: scene.time
        property real uAmplitude: scene.amplitude
        property real uTurbulence: scene.turbulence
        property real uAlpha: scene.waveAlpha
        property size uSize: Qt.size(width, height)

        layer.enabled: scene.multisample
        layer.samples: 4

        vertexShader: Qt.resolvedUrl("../shaders/wave.vert.qsb")
        fragmentShader: Qt.resolvedUrl("../shaders/wave.frag.qsb")
    }

    ShaderEffect {
        id: sparkles
        // Sparkles only ever appear in the central band; covering just that
        // band avoids shading ~60% of the screen for nothing.
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height * 0.4
        visible: scene.sparklesVisible && scene.sparkleDensity > 0 && scene.sparkleAlpha > 0
        blending: true

        property real uTime: scene.time
        property real uDensity: scene.sparkleDensity
        property real uAlpha: scene.sparkleAlpha
        property size uSize: Qt.size(width, height)

        fragmentShader: Qt.resolvedUrl("../shaders/particles.frag.qsb")
    }
}

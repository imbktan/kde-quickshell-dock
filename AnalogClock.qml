import Quickshell
import QtQuick

// A wall clock: numbers round the dial, a tick for every minute, and hour,
// minute and second hands. Drawn in the panel's colours, with the second
// hand in red, as on a station clock, so it stands apart from the other two.
// Sized by its width; everything inside scales with it.
Item {
    id: root

    // Set false while nobody can see it, and it stops ticking.
    property bool running: true

    readonly property real centre: width / 2

    height: width

    SystemClock {
        id: clock
        enabled: root.running
        precision: SystemClock.Seconds
    }

    // The dial, faintly lifted off the card.
    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Qt.rgba(1, 1, 1, 0.05)
        border.color: Config.border
        border.width: Config.borderWidth
    }

    // Minute ticks, with the hours' longer and brighter.
    Repeater {
        model: 60

        Rectangle {
            required property int index
            readonly property bool hour: index % 5 === 0

            width: hour ? 2 : 1
            height: root.width * (hour ? 0.07 : 0.04)
            x: root.centre - width / 2
            y: root.width * 0.04
            radius: width / 2
            antialiasing: true
            color: hour ? Config.statsTextSecondary : Config.statsTextMuted
            opacity: hour ? 1 : 0.6

            transform: Rotation {
                origin.x: width / 2
                origin.y: root.centre - root.width * 0.04
                angle: index * 6
            }
        }
    }

    Repeater {
        model: 12

        Text {
            required property int index
            readonly property real angle: (index + 1) * Math.PI / 6
            readonly property real reach: root.width * 0.3

            x: root.centre + reach * Math.sin(angle) - width / 2
            y: root.centre - reach * Math.cos(angle) - height / 2
            text: index + 1
            color: Config.statsTextSecondary
            font.pixelSize: Math.round(root.width * 0.12)
            font.weight: Font.DemiBold
        }
    }

    // Each hand pivots on the centre, with a short tail behind it.
    component Hand: Rectangle {
        id: hand

        property real length
        property real tail: 0
        property real angle

        x: root.centre - width / 2
        y: root.centre - length
        height: length + tail
        radius: width / 2
        antialiasing: true

        transform: Rotation {
            origin.x: hand.width / 2
            origin.y: hand.length
            angle: hand.angle
        }
    }

    Hand {
        width: Math.max(2, root.width * 0.035)
        length: root.width * 0.25
        tail: root.width * 0.05
        angle: (clock.hours % 12 + clock.minutes / 60) * 30
        color: Config.statsText
    }

    Hand {
        width: Math.max(2, root.width * 0.025)
        length: root.width * 0.37
        tail: root.width * 0.05
        angle: (clock.minutes + clock.seconds / 60) * 6
        color: Config.statsText
    }

    Hand {
        width: 1
        length: root.width * 0.4
        tail: root.width * 0.1
        angle: clock.seconds * 6
        color: Config.statsSecondHand
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.max(5, root.width * 0.07)
        height: width
        radius: width / 2
        color: Config.statsText
        border.color: Config.statsSecondHand
        border.width: 1.5
    }
}

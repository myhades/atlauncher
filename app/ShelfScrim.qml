import QtQuick 2.9

Item {
    anchors.fill: parent
    // Legibility scrims: top 20% and bottom 42%.
    Rectangle {
        width: 1920; height: 216
        gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.28) } GradientStop { position: 1; color: 'transparent' } }
    }
    Rectangle {
        y: 1080 - 454; width: 1920; height: 454
        gradient: Gradient { GradientStop { position: 0; color: 'transparent' } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.34) } }
    }
}

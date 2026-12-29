import QtQuick
import QtQuick.Controls

Rectangle {
    width: 800; height: 500
    color: "#100820"
    Image {
        anchors.fill: parent
        source: "novae-installer.png"
        fillMode: Image.PreserveAspectCrop
        opacity: 0.30
    }
    Column {
        anchors.centerIn: parent
        width: parent.width * 0.82
        spacing: 18
        Text { text: "Novae Linux"; color: "#f5eaff"; font.pixelSize: 42; font.bold: true }
        Text { text: "dream  •  build  •  explore"; color: "#c38aff"; font.pixelSize: 20 }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            color: "#eee4ff"
            font.pixelSize: 17
            text: "A thoughtfully branded KDE Plasma desktop. Your installation is already included on this image; no operating-system download is required."
        }
    }
}

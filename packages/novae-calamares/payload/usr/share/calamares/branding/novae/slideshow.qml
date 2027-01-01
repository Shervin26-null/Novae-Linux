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
            text: "The base system comes from the live image. Stay online while Novae installs your desktop and updates. You can switch between NovaeDark and NovaeLight after login."
        }
    }
}

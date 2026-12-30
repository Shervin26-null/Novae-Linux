import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    width: Screen.width; height: Screen.height
    color: "#090414"
    property string accent: "#b36aff"
    Image { anchors.fill: parent; source: "background.png"; fillMode: Image.PreserveAspectCrop }
    Rectangle { anchors.fill: parent; color: "#080312"; opacity: 0.30 }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(parent.width * 0.34, 520)
        spacing: 16
        Image { source: "logo.png"; Layout.alignment: Qt.AlignHCenter; sourceSize.width: 112; sourceSize.height: 112; Layout.preferredWidth: 112; Layout.preferredHeight: 112 }
        Label { text: "Novae Linux"; color: "#f6eaff"; font.pixelSize: 36; font.bold: true; Layout.alignment: Qt.AlignHCenter }
        Label { text: "dream  •  build  •  explore"; color: "#d2a4ff"; font.pixelSize: 16; Layout.alignment: Qt.AlignHCenter }
        ComboBox {
            id: userSelect
            Layout.fillWidth: true
            model: userModel
            textRole: "name"
            currentIndex: Math.max(0, userModel.lastIndex)
        }
        TextField {
            id: passwordBox
            Layout.fillWidth: true
            placeholderText: "Password"
            echoMode: TextInput.Password
            focus: true
            onAccepted: sddm.login(userSelect.currentText, passwordBox.text, sessionSelect.currentIndex)
        }
        ComboBox { id: sessionSelect; Layout.fillWidth: true; model: sessionModel; textRole: "name"; currentIndex: Math.max(0, sessionModel.lastIndex) }
        Button {
            Layout.fillWidth: true
            text: "Sign in"
            onClicked: sddm.login(userSelect.currentText, passwordBox.text, sessionSelect.currentIndex)
            background: Rectangle { radius: 8; color: "#7135ad"; border.color: "#c38aff" }
            contentItem: Label { text: parent.text; color: "white"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; font.bold: true }
        }
        RowLayout {
            Layout.fillWidth: true
            Button { text: "Restart"; onClicked: sddm.reboot() }
            Item { Layout.fillWidth: true }
            Button { text: "Shut down"; onClicked: sddm.powerOff() }
        }
        Label { text: "0.1 • Rolling"; color: "#bca8d0"; Layout.alignment: Qt.AlignHCenter }
    }
    Connections {
        target: sddm
        function onLoginFailed() { passwordBox.text = ""; passwordBox.placeholderText = "Incorrect password — try again" }
    }
}

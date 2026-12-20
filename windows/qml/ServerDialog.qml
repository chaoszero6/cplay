import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// Add or edit a network source. The connection is tested before saving.
Popup {
    id: dlg
    property string editId: ""
    property string type: "jellyfin"
    property bool busy: false
    property bool loginWaiting: false  // browser sign-in (Nextcloud) or Quick Connect (Jellyfin) in progress
    property string qcCode: ""         // Jellyfin Quick Connect code to approve in another session
    property string error: ""
    readonly property var info: net.serverTypes.find(t => t.key === type) || ({})
    readonly property bool needsUser: info.needsUser === true
    readonly property bool needsTls: info.needsTls === true

    function startLogin() {
        if (busy) return
        error = ""
        busy = true
        loginWaiting = true
        net.startNextcloudLogin(addressField.text, nameField.text, trustBox.checked)
    }
    function startQuickConnect() {
        if (busy) return
        error = ""
        qcCode = ""
        busy = true
        loginWaiting = true
        net.startQuickConnect(addressField.text, nameField.text, trustBox.checked)
    }
    function cancelLogin() {
        if (type === "jellyfin") net.cancelQuickConnect()
        else net.cancelNextcloudLogin()
        busy = false
        loginWaiting = false
        qcCode = ""
    }
    function openNew(kind) {
        loginWaiting = false
        qcCode = ""
        editId = ""
        type = kind || "jellyfin"
        nameField.text = ""; addressField.text = ""; userField.text = ""; passwordField.text = ""
        trustBox.checked = false
        error = ""; busy = false
        open()
        addressField.forceActiveFocus()
    }
    function openEdit(id) {
        loginWaiting = false
        qcCode = ""
        const s = net.server(id)
        editId = id
        type = s.type
        nameField.text = s.name; addressField.text = s.address; userField.text = s.user; passwordField.text = ""
        trustBox.checked = s.trustCert === true
        error = ""; busy = false
        open()
    }
    function submit() {
        if (busy) return
        error = ""
        busy = true
        net.saveServer({ id: editId, type: type, name: nameField.text, address: addressField.text, user: userField.text, password: passwordField.text, trustCert: trustBox.checked })
    }

    modal: true
    focus: true
    anchors.centerIn: Overlay.overlay
    width: Math.min(560, (parent ? parent.width : 600) - 40)
    padding: 22
    closePolicy: busy ? Popup.NoAutoClose : Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: Rectangle { radius: 12; color: Theme.pageSurface; border.color: Theme.pageBorder }
    Overlay.modal: Rectangle { color: "#99000000" }

    Connections {
        target: net
        function onNextcloudLoginUrl(url) { Qt.openUrlExternally(url) }
        function onQuickConnectCode(code) { dlg.qcCode = code }
        function onServerSaved(ok, message, id) {
            if (!dlg.opened) return
            dlg.busy = false
            dlg.loginWaiting = false
            dlg.qcCode = ""
            if (ok) dlg.close()
            else dlg.error = message
        }
    }

    contentItem: ColumnLayout {
        spacing: 10
        Text { text: dlg.editId.length > 0 ? "Edit network source" : "Add a network source"; color: Theme.pageText; font.family: Theme.fontFamily; font.pixelSize: 18; font.weight: Font.DemiBold }

        Flow {
            Layout.fillWidth: true
            spacing: 6
            visible: dlg.editId.length === 0
            Repeater {
                model: net.serverTypes
                Chip { required property var modelData; text: modelData.label; checked: dlg.type === modelData.key; onClicked: { dlg.type = modelData.key; dlg.error = "" } }
            }
        }
        Text { Layout.fillWidth: true; wrapMode: Text.Wrap; text: dlg.info.help || ""; color: Theme.pageTextMuted; font.family: Theme.fontFamily; font.pixelSize: 12 }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 12
            rowSpacing: 8
            Text { text: "Address"; color: Theme.pageText; font.family: Theme.fontFamily; font.pixelSize: 13 }
            PageField { id: addressField; Layout.fillWidth: true; placeholderText: dlg.info.addressHint || ""; onAccepted: dlg.submit() }
            Text { visible: dlg.needsUser; text: "User name"; color: Theme.pageText; font.family: Theme.fontFamily; font.pixelSize: 13 }
            PageField { id: userField; visible: dlg.needsUser; Layout.fillWidth: true; placeholderText: dlg.type === "smb" || dlg.type === "ftp" ? "Empty for guest access" : ""; onAccepted: dlg.submit() }
            Text { visible: dlg.needsUser; text: "Password"; color: Theme.pageText; font.family: Theme.fontFamily; font.pixelSize: 13 }
            PageField {
                id: passwordField
                visible: dlg.needsUser
                Layout.fillWidth: true
                echoMode: TextInput.Password
                placeholderText: dlg.editId.length > 0 ? "Unchanged" : ""
                onAccepted: dlg.submit()
            }
            Text { text: "Name"; color: Theme.pageText; font.family: Theme.fontFamily; font.pixelSize: 13 }
            PageField { id: nameField; Layout.fillWidth: true; placeholderText: "Optional"; onAccepted: dlg.submit() }
        }

        // Self-signed HTTPS: off by default, accepted per server by the user (spec 19.8)
        Item {
            id: trustRow
            Layout.fillWidth: true
            visible: dlg.needsTls
            implicitHeight: trustLayout.implicitHeight

            MouseArea { anchors.fill: parent; enabled: !dlg.busy; onClicked: trustBox.toggle() }

            RowLayout {
                id: trustLayout
                width: parent.width
                spacing: 10
                AbstractButton {
                    id: trustBox
                    checkable: true
                    enabled: !dlg.busy
                    Layout.alignment: Qt.AlignTop
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18
                    Accessible.role: Accessible.CheckBox
                    Accessible.name: "Trust this server's certificate"
                    background: Rectangle {
                        radius: 4
                        color: trustBox.checked ? Theme.pageAccent : "transparent"
                        border.color: trustBox.checked ? Theme.pageAccent : Theme.pageBorder
                        border.width: 1
                    }
                    contentItem: Text {
                        text: "\u2713"
                        visible: trustBox.checked
                        color: "white"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.pixelSize: 12
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true; wrapMode: Text.Wrap
                        text: "Trust this server's certificate (self-signed)"
                        color: Theme.pageText; font.family: Theme.fontFamily; font.pixelSize: 13
                    }
                    Text {
                        Layout.fillWidth: true; wrapMode: Text.Wrap
                        text: "Only for a server you control. The connection stays encrypted, but CPlay can't check who answers."
                        color: Theme.pageTextMuted; font.family: Theme.fontFamily; font.pixelSize: 11
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            visible: dlg.error.length > 0
            implicitHeight: errText.implicitHeight + 16
            radius: 6
            color: Qt.rgba(1, 0.36, 0.36, 0.12)
            border.color: Theme.danger
            Text { id: errText; anchors { fill: parent; margins: 8 } wrapMode: Text.Wrap; text: dlg.error; color: Theme.lightPages ? "#B42318" : "#FF8A8A"; font.family: Theme.fontFamily; font.pixelSize: 13 }
        }
        Text {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            visible: dlg.qcCode.length > 0
            text: "Code " + dlg.qcCode + "  — approve it in Jellyfin: Profile › Quick Connect"
            color: Theme.pageText; font.family: Theme.fontFamily; font.pixelSize: 16; font.weight: Font.DemiBold
        }
        Text {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            visible: dlg.needsUser
            text: "Passwords are encrypted for your Windows account and only sent to this server."
            color: Theme.pageTextMuted; font.family: Theme.fontFamily; font.pixelSize: 11
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 6
            spacing: 8
            BusyIndicator { visible: dlg.busy; running: dlg.busy; Layout.preferredWidth: 24; Layout.preferredHeight: 24 }
            Text {
                visible: dlg.busy
                text: dlg.loginWaiting ? (dlg.qcCode.length > 0 ? "Waiting for approval…" : "Waiting for sign-in in your browser…") : "Connecting…"
                color: Theme.pageTextMuted; font.family: Theme.fontFamily; font.pixelSize: 13
            }
            Item { Layout.fillWidth: true }
            PageButton { text: "Cancel"; enabled: !dlg.busy || dlg.loginWaiting; onClicked: dlg.loginWaiting ? dlg.cancelLogin() : dlg.close() }
            PageButton {
                text: "Quick Connect"
                visible: dlg.type === "jellyfin"
                enabled: !dlg.busy && addressField.text.trim().length > 0
                onClicked: dlg.startQuickConnect()
            }
            PageButton {
                text: "Sign in with browser"
                visible: dlg.type === "nextcloud"
                enabled: !dlg.busy && addressField.text.trim().length > 0
                onClicked: dlg.startLogin()
            }
            PageButton { text: dlg.editId.length > 0 ? "Save" : "Connect"; primary: true; enabled: !dlg.busy && addressField.text.trim().length > 0; onClicked: dlg.submit() }
        }
    }
}

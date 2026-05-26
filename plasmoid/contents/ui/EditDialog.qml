import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs as QD
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

// Add / edit dialog.
//
// Two modes:
//   openNew()      -> manual add form (writes via nmcli connection add).
//   openEdit(conn) -> settings for an existing connection: the Remember
//                     passphrase toggle (NM secret flag + KWallet). Editing the
//                     full field set of an imported profile in place is out of
//                     scope for v1; the form fields are shown read-friendly and
//                     the actionable control is the passphrase toggle. Manual
//                     connections can still be re-added.
//
// `ctrl` is the PlasmoidItem (main.qml), injected by FullRepresentation.
PC3.Dialog {
    id: dlg
    property var ctrl: null
    property bool editing: false
    property var conn: null

    modal: true
    title: editing ? i18n("Edit %1", conn ? conn.name : "") : i18n("Add VPN connection")
    standardButtons: editing ? PC3.Dialog.Close : (PC3.Dialog.Ok | PC3.Dialog.Cancel)
    width: Kirigami.Units.gridUnit * 26

    function openNew() {
        editing = false
        conn = null
        nameField.text = ""
        hostField.text = ""
        portField.text = "1194"
        protoBox.currentIndex = 0
        caField.text = ""
        certField.text = ""
        keyField.text = ""
        cipherField.text = ""
        authField.text = ""
        open()
    }

    function openEdit(c) {
        editing = true
        conn = c
        // Trigger a read of cert-pass-flags. Result lands in ctrl.passFlags[uuid].
        ctrl.readPassFlag(c.uuid)
        open()
    }

    // Reflect the cached pass-flag value for the open connection.
    // 0 = system-stored, 1 = agent-owned (KWallet), 2 = not-saved (ask), 4 = not-required.
    // "Remember" means stored: flag 0 or 1.
    readonly property int currentFlag: (dlg.editing && dlg.conn && ctrl.passFlags[dlg.conn.uuid] !== undefined)
        ? ctrl.passFlags[dlg.conn.uuid] : -1

    onAccepted: {
        if (editing) return
        var fields = {
            name: nameField.text.trim() || "vpn",
            host: hostField.text.trim(),
            port: portField.text.trim(),
            proto: protoBox.currentText,
            ca: caField.text.trim(),
            cert: certField.text.trim(),
            key: keyField.text.trim(),
            cipher: cipherField.text.trim(),
            auth: authField.text.trim()
        }
        if (!fields.host) { return }
        ctrl.addManual(fields)
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        // ---- Remember passphrase (edit mode) ----
        RowLayout {
            visible: dlg.editing
            Layout.fillWidth: true
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label { text: i18n("Remember key passphrase"); font.bold: true }
                Label {
                    text: i18n("Store the private-key passphrase in KWallet so toggling on does not prompt.")
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    color: Kirigami.Theme.disabledTextColor
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
            }
            PC3.Switch {
                id: rememberSwitch
                checked: dlg.currentFlag === 0 || dlg.currentFlag === 1
                onToggled: if (dlg.conn) ctrl.setRemember(dlg.conn.uuid, checked)
            }
        }

        Label {
            visible: dlg.editing
            text: i18n("To change profile details, remove and re-import the .ovpn, or add a new manual connection.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            color: Kirigami.Theme.disabledTextColor
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        // ---- Manual add form (new mode) ----
        Kirigami.FormLayout {
            visible: !dlg.editing
            Layout.fillWidth: true

            TextField { id: nameField; Kirigami.FormData.label: i18n("Name:"); placeholderText: i18n("My VPN") }
            TextField { id: hostField; Kirigami.FormData.label: i18n("Server host:"); placeholderText: i18n("vpn.example.com or 1.2.3.4") }
            TextField { id: portField; Kirigami.FormData.label: i18n("Port:"); text: "1194"; inputMethodHints: Qt.ImhDigitsOnly }
            ComboBox  { id: protoBox;  Kirigami.FormData.label: i18n("Protocol:"); model: ["udp", "tcp"] }
            TextField { id: caField;   Kirigami.FormData.label: i18n("CA cert path:"); placeholderText: i18n("/path/to/ca.crt") }
            TextField { id: certField; Kirigami.FormData.label: i18n("Client cert path:"); placeholderText: i18n("/path/to/client.crt") }
            TextField { id: keyField;  Kirigami.FormData.label: i18n("Client key path:"); placeholderText: i18n("/path/to/client.key") }
            TextField { id: cipherField; Kirigami.FormData.label: i18n("Cipher (optional):"); placeholderText: i18n("AES-256-GCM") }
            TextField { id: authField; Kirigami.FormData.label: i18n("Auth digest (optional):"); placeholderText: i18n("SHA256") }
        }

        Label {
            visible: !dlg.editing
            text: i18n("For files with everything inline, use Import .ovpn instead.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            color: Kirigami.Theme.disabledTextColor
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
    }
}

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs as QD
import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PE
import org.kde.kirigami as Kirigami

// Popup: the VPN list with per-row toggle and actions, plus import / add.
// `root` is the PlasmoidItem (main.qml) reachable as the fullRepresentation's
// implicit parent context property `plasmoid.rootItem` is not portable, so we
// reference the functions/state through the bound `root` id from main.qml,
// which Plasma exposes to the representation.
ColumnLayout {
    id: full
    Layout.preferredWidth: Kirigami.Units.gridUnit * 26
    Layout.preferredHeight: Kirigami.Units.gridUnit * 30
    spacing: Kirigami.Units.smallSpacing

    // main.qml is the PlasmoidItem; its id `root` is in scope for representations.
    readonly property var ctrl: root

    RowLayout {
        Layout.fillWidth: true
        PE.Heading { level: 3; text: i18n("VPN connections"); Layout.fillWidth: true }
        PC3.ToolButton {
            icon.name: "view-refresh"
            ToolTip.visible: hovered
            ToolTip.text: i18n("Refresh")
            onClicked: ctrl.refresh()
        }
    }

    Label {
        visible: ctrl.lastError.length > 0
        text: i18n("Error: %1", ctrl.lastError)
        color: Kirigami.Theme.negativeTextColor
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }

    Rectangle { Layout.fillWidth: true; height: 1; color: Kirigami.Theme.disabledTextColor; opacity: 0.4 }

    ScrollView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true

        ListView {
            id: list
            spacing: Kirigami.Units.smallSpacing
            model: ctrl.connections

            delegate: ColumnLayout {
                width: list.width
                spacing: 2

                property var conn: modelData
                property var rs: ctrl.rowStatus[modelData.uuid]
                property bool isActive: ctrl.nm.isActive(modelData.state)
                property bool isActivating: ctrl.nm.isActivating(modelData.state)
                property bool busy: ctrl.busyUuid === modelData.uuid

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Rectangle {
                        width: 10; height: 10; radius: 5
                        color: isActive ? Kirigami.Theme.positiveTextColor
                             : isActivating ? Kirigami.Theme.neutralTextColor
                             : (rs && rs.kind === "error") ? Kirigami.Theme.negativeTextColor
                             : Kirigami.Theme.disabledTextColor
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Label {
                            text: conn.name
                            font.bold: isActive
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Label {
                            text: isActivating ? i18n("connecting…")
                                : isActive ? i18n("connected")
                                : i18n("off")
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            color: Kirigami.Theme.disabledTextColor
                        }
                    }

                    PC3.ToolButton {
                        icon.name: "document-edit"
                        ToolTip.visible: hovered
                        ToolTip.text: i18n("Edit / settings")
                        onClicked: editDialog.openEdit(conn)
                    }
                    PC3.ToolButton {
                        icon.name: "document-save-as"
                        ToolTip.visible: hovered
                        ToolTip.text: i18n("Export to .ovpn")
                        onClicked: { exportDialog.uuid = conn.uuid; exportDialog.currentFile = "file://" + conn.name + ".ovpn"; exportDialog.open() }
                    }
                    PC3.ToolButton {
                        icon.name: "edit-delete"
                        ToolTip.visible: hovered
                        ToolTip.text: i18n("Remove")
                        onClicked: { confirmDelete.conn = conn; confirmDelete.open() }
                    }

                    PC3.Switch {
                        checked: isActive || isActivating
                        enabled: !busy
                        onToggled: ctrl.toggle(conn)
                    }
                }

                // Per-row hint (needs-secret / error) shown under the row.
                Label {
                    visible: rs !== undefined && rs.msg
                    text: rs ? rs.msg : ""
                    color: rs && rs.kind === "needs-secret" ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.negativeTextColor
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.gridUnit
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Kirigami.Theme.disabledTextColor; opacity: 0.2 }
            }

            // Empty state.
            PE.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 4
                visible: list.count === 0
                iconName: "network-vpn"
                text: i18n("No VPN connections")
                explanation: i18n("Import an .ovpn file or add one manually.")
            }
        }
    }

    Rectangle { Layout.fillWidth: true; height: 1; color: Kirigami.Theme.disabledTextColor; opacity: 0.4 }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        PC3.Button {
            text: i18n("Import .ovpn")
            icon.name: "document-import"
            Layout.fillWidth: true
            onClicked: importDialog.open()
        }
        PC3.Button {
            text: i18n("Add manually")
            icon.name: "list-add"
            Layout.fillWidth: true
            onClicked: editDialog.openNew()
        }
    }

    // ---- Dialogs ----
    QD.FileDialog {
        id: importDialog
        title: i18n("Select an OpenVPN profile")
        nameFilters: [i18n("OpenVPN profiles (*.ovpn *.conf)"), i18n("All files (*)")]
        onAccepted: ctrl.importFile(urlToPath(selectedFile))
    }

    QD.FileDialog {
        id: exportDialog
        property string uuid: ""
        title: i18n("Export VPN profile")
        fileMode: QD.FileDialog.SaveFile
        onAccepted: ctrl.exportConn(uuid, urlToPath(selectedFile))
    }

    PC3.Dialog {
        id: confirmDelete
        property var conn: null
        modal: true
        title: i18n("Remove VPN")
        standardButtons: PC3.Dialog.Ok | PC3.Dialog.Cancel
        Label {
            text: confirmDelete.conn ? i18n("Remove \"%1\"? This deletes the NetworkManager connection.", confirmDelete.conn.name) : ""
            wrapMode: Text.Wrap
        }
        onAccepted: if (conn) ctrl.removeConn(conn.uuid)
    }

    EditDialog { id: editDialog; ctrl: full.ctrl }

    function urlToPath(url) {
        var s = String(url)
        if (s.indexOf("file://") === 0) s = s.substring(7)
        return decodeURIComponent(s)
    }
}

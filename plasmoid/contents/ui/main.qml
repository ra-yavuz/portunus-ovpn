// portunus-ovpn KDE Plasma 6 plasmoid root.
//
// Plasma 6 imports must be unversioned. Versioned imports
// ("org.kde.plasma.plasmoid 2.0") silently load a Plasma 5-shaped PlasmoidItem
// without toolTipMainText / toolTipSubText.
//
// The widget is a thin front end over NetworkManager's CLI: it lists VPN
// connections, toggles them, imports/edits/removes/exports .ovpn profiles, and
// remembers the key passphrase via NM's secret flags + KWallet. All nmcli
// command building and output parsing lives in Nmcli.qml; this file owns the
// single executable DataSource and the connection model.
//
// Provided AS IS, without warranty of any kind.

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PE
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // ---- State ----
    // connections: [{name, uuid, type, state}] for VPN-type rows only.
    property var connections: []
    property int activeCount: 0
    property string lastError: ""
    // Per-uuid transient status set by a toggle attempt: "needs-secret"|"error".
    // Cleared on the next successful refresh that shows the expected state.
    property var rowStatus: ({})
    // uuid currently mid-toggle, to show a busy state and ignore double clicks.
    property string busyUuid: ""
    // uuid -> cert-pass-flags value (0|1|2|4); -1 means unknown.
    property var passFlags: ({})

    readonly property var nm: Nmcli {}

    // ---- Tray text ----
    toolTipMainText: activeCount > 0
        ? i18np("%1 VPN active", "%1 VPNs active", activeCount)
        : i18n("No VPN active")
    toolTipSubText: buildTooltip()

    function buildTooltip() {
        if (lastError) return i18n("Error: %1", lastError)
        var lines = []
        for (var i = 0; i < connections.length; i++) {
            var c = connections[i]
            if (nm.isActive(c.state)) lines.push("● " + c.name)
            else if (nm.isActivating(c.state)) lines.push("◌ " + c.name + i18n(" (connecting)"))
        }
        return lines.length ? lines.join("\n") : i18n("Click to choose a VPN")
    }

    // ---- Backend invocation ----
    P5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []
        // sourceName -> { tag, uuid }
        property var pending: ({})

        onNewData: (sourceName, data) => {
            var stdout = (data["stdout"] || "")
            var stderr = (data["stderr"] || "")
            var code = data["exit code"]
            var info = pending[sourceName] || { tag: "list" }
            delete pending[sourceName]
            disconnectSource(sourceName)
            root.handle(info, code, stdout, stderr)
        }

        function exec(cmd, tag, uuid) {
            pending[cmd] = { tag: tag, uuid: uuid || "" }
            connectSource(cmd)
        }
    }

    // ---- Operations ----
    function refresh() {
        runner.exec(nm.listCmd(), "list")
    }

    function toggle(conn) {
        if (busyUuid) return
        busyUuid = conn.uuid
        if (nm.isActive(conn.state) || nm.isActivating(conn.state)) {
            runner.exec(nm.downCmd(conn.uuid), "down", conn.uuid)
            return
        }
        // Turning ON. Single-active mode: bring down other active VPNs first,
        // then bring this one up. We chain: each down completes, the final up
        // runs. Simpler and race-free: down others synchronously via one shell
        // command, then up.
        if (!plasmoid.configuration.allowMultipleActive) {
            var downs = []
            for (var i = 0; i < connections.length; i++) {
                var c = connections[i]
                if (c.uuid !== conn.uuid && (nm.isActive(c.state) || nm.isActivating(c.state))) {
                    downs.push(nm.downCmd(c.uuid))
                }
            }
            if (downs.length) {
                // Run all downs then the up in a single shell invocation so the
                // single-active invariant holds even if state is stale.
                var chained = downs.join("; ") + "; " + nm.upCmd(conn.uuid)
                runner.exec(chained, "up", conn.uuid)
                return
            }
        }
        runner.exec(nm.upCmd(conn.uuid), "up", conn.uuid)
    }

    function importFile(path) {
        if (!path) return
        runner.exec(nm.importCmd(path), "import")
    }

    function removeConn(uuid) {
        runner.exec(nm.deleteCmd(uuid), "delete")
    }

    function exportConn(uuid, file) {
        if (!file) return
        runner.exec(nm.exportCmd(uuid, file), "export")
    }

    function setRemember(uuid, remember) {
        runner.exec(nm.rememberPassCmd(uuid, remember), "remember", uuid)
    }

    function addManual(fields) {
        runner.exec(nm.addCmd(fields), "import")
    }

    function readPassFlag(uuid) {
        runner.exec(nm.passFlagCmd(uuid), "passflag", uuid)
    }

    // ---- Result handling ----
    function handle(info, code, stdout, stderr) {
        var out = (stdout + "\n" + stderr).trim()
        switch (info.tag) {
        case "list":
            handleList(stdout)
            break
        case "up":
            handleUp(info.uuid, code, out)
            break
        case "down":
            busyUuid = ""
            if (Number(code) !== 0) setRowStatus(info.uuid, "error", nm.firstError(out))
            Qt.callLater(refresh)
            break
        case "import":
        case "delete":
        case "export":
            if (Number(code) !== 0) lastError = nm.firstError(out)
            else lastError = ""
            Qt.callLater(refresh)
            break
        case "remember":
            if (Number(code) !== 0) lastError = nm.firstError(out)
            // Refresh the cached flag for any open dialog.
            if (info.uuid) readPassFlag(info.uuid)
            Qt.callLater(refresh)
            break
        case "passflag":
            var flag = nm.parsePassFlag(stdout)
            var pf = Object.assign({}, passFlags)
            pf[info.uuid] = flag
            passFlags = pf
            break
        }
    }

    function handleList(stdout) {
        var rows = nm.vpnsOnly(nm.parseList(stdout))
        var active = 0
        for (var i = 0; i < rows.length; i++) {
            if (nm.isActive(rows[i].state)) active++
        }
        connections = rows
        activeCount = active
        lastError = ""
    }

    function handleUp(uuid, code, out) {
        busyUuid = ""
        var cls = nm.classifyUp(code, out)
        if (cls === "ok") {
            clearRowStatus(uuid)
        } else if (cls === "needs-secret") {
            setRowStatus(uuid, "needs-secret",
                i18n("Key passphrase not stored. Connect once and let KWallet remember it, or enable Remember passphrase."))
        } else {
            setRowStatus(uuid, "error", nm.firstError(out))
        }
        Qt.callLater(refresh)
    }

    function setRowStatus(uuid, kind, msg) {
        var s = Object.assign({}, rowStatus)
        s[uuid] = { kind: kind, msg: msg }
        rowStatus = s
    }
    function clearRowStatus(uuid) {
        if (rowStatus[uuid] === undefined) return
        var s = Object.assign({}, rowStatus)
        delete s[uuid]
        rowStatus = s
    }

    Component.onCompleted: refresh()

    // Fallback poll. nmcli has a `monitor` mode but it blocks; for a panel
    // widget a light poll on the configured interval is the pragmatic choice
    // and keeps the executable engine stateless.
    Timer {
        interval: Math.max(2, plasmoid.configuration.refreshIntervalSec) * 1000
        running: true
        repeat: true
        onTriggered: if (!busyUuid) root.refresh()
    }

    // ---- Compact representation: VPN icon, colored by state ----
    compactRepresentation: MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onClicked: root.expanded = !root.expanded

        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height)
            height: width
            source: root.activeCount > 0 ? "network-vpn" : "network-vpn-symbolic"
            color: root.activeCount > 0
                ? Kirigami.Theme.positiveTextColor
                : (root.lastError ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor)
            opacity: root.activeCount > 0 ? 1.0 : 0.7
            isMask: root.activeCount > 0
        }
    }

    // ---- Full representation (popup) ----
    fullRepresentation: FullRepresentation {}
}

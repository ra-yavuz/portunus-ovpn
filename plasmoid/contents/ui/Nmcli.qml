import QtQuick

// Nmcli: pure command builders + output parsers for NetworkManager's CLI.
//
// This object runs nothing itself. main.qml owns the single
// Plasma5Support.DataSource (engine "executable") and calls these helpers to
// build a shell string and to parse the captured stdout/stderr/exit code. All
// nmcli knowledge lives here so the UI never hand-writes a flag.
//
// Field/flag set verified against nmcli 1.54.3 on this machine:
//   list   : nmcli -t -f NAME,UUID,TYPE,STATE connection show
//   up     : nmcli connection up uuid <uuid>
//   down   : nmcli connection down uuid <uuid>
//   import : nmcli connection import type openvpn file <path>
//   delete : nmcli connection delete uuid <uuid>
//   export : nmcli connection export uuid <uuid> <file>
//   modify : nmcli connection modify uuid <uuid> +vpn.data cert-pass-flags=<n>
QtObject {
    id: nm

    // ---- shell quoting ----
    // Single-quote and escape embedded single quotes. Every interpolated value
    // (uuid, path, host) MUST go through this; uuids are NM-generated but paths
    // are user-supplied.
    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }

    // ---- command builders ----

    // Terse listing of every connection. Parsed by parseList().
    function listCmd() {
        return "nmcli -t -f NAME,UUID,TYPE,STATE connection show";
    }

    function upCmd(uuid)     { return "nmcli connection up uuid " + q(uuid) + " 2>&1"; }
    function downCmd(uuid)   { return "nmcli connection down uuid " + q(uuid) + " 2>&1"; }
    function deleteCmd(uuid) { return "nmcli connection delete uuid " + q(uuid) + " 2>&1"; }

    function importCmd(path) {
        return "nmcli connection import type openvpn file " + q(path) + " 2>&1";
    }

    function exportCmd(uuid, file) {
        return "nmcli connection export uuid " + q(uuid) + " " + q(file) + " 2>&1";
    }

    // Toggle whether the key passphrase is remembered.
    //   remember=true  -> cert-pass-flags=1 (agent-owned, kept in KWallet)
    //   remember=false -> cert-pass-flags=2 (not-saved, ask each time)
    function rememberPassCmd(uuid, remember) {
        var flag = remember ? "1" : "2";
        return "nmcli connection modify uuid " + q(uuid)
             + " +vpn.data cert-pass-flags=" + flag + " 2>&1";
    }

    // Read the current cert-pass-flags for a connection (to show toggle state).
    function passFlagCmd(uuid) {
        return "nmcli -t -f vpn.data connection show uuid " + q(uuid);
    }

    // Manual add of an OpenVPN connection from explicit fields.
    // Builds a connection then sets gateway/proto/auth via modify. ca/cert/key
    // are file paths NM will read. Returns a single chained command.
    function addCmd(fields) {
        // fields: { name, host, port, proto, ca, cert, key, auth, cipher }
        var name = fields.name || "vpn";
        var parts = [];
        // ifname '*' = any interface (verified against nmcli 1.54.3: a plain
        // shell-quoted asterisk is accepted as the wildcard token).
        parts.push("nmcli connection add type vpn vpn-type openvpn"
                 + " con-name " + q(name)
                 + " ifname '*'");
        // Gateway "host:port:proto" is how NM's openvpn plugin stores the remote.
        var remote = fields.host;
        if (fields.port) remote += ":" + fields.port;
        if (fields.proto) remote += ":" + fields.proto;
        var setData = [];
        setData.push("remote=" + remote);
        setData.push("connection-type=tls");
        if (fields.ca)     setData.push("ca=" + fields.ca);
        if (fields.cert)   setData.push("cert=" + fields.cert);
        if (fields.key)    setData.push("key=" + fields.key);
        if (fields.cipher) setData.push("cipher=" + fields.cipher);
        if (fields.auth)   setData.push("auth=" + fields.auth);
        // Each vpn.data entry is "k=v"; join with comma for one modify call.
        var dataStr = setData.join(", ");
        parts.push("nmcli connection modify " + q(name)
                 + " vpn.data " + q(dataStr));
        return parts.join(" && ") + " 2>&1";
    }

    // ---- parsers ----

    // Parse `listCmd` terse output into [{name, uuid, type, state}].
    // Terse rows are colon-separated. NM escapes literal ':' and '\' inside
    // fields as '\:' and '\\'; split on UNescaped colons.
    function parseList(stdout) {
        var rows = [];
        var lines = String(stdout).split("\n");
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i];
            if (!line) continue;
            var f = splitTerse(line);
            if (f.length < 4) continue;
            rows.push({ name: f[0], uuid: f[1], type: f[2], state: f[3] });
        }
        return rows;
    }

    // Keep only VPN-type rows.
    function vpnsOnly(rows) {
        return rows.filter(function (r) { return r.type === "vpn"; });
    }

    // Active = STATE field is "activated" (or "activating" mid-transition).
    function isActive(state)     { return state === "activated"; }
    function isActivating(state) { return state === "activating"; }

    // Split a terse line on unescaped ':' and unescape '\:' '\\'.
    function splitTerse(line) {
        var out = [];
        var cur = "";
        for (var i = 0; i < line.length; i++) {
            var c = line[i];
            if (c === "\\" && i + 1 < line.length) {
                cur += line[i + 1];
                i++;
            } else if (c === ":") {
                out.push(cur);
                cur = "";
            } else {
                cur += c;
            }
        }
        out.push(cur);
        return out;
    }

    // Pull cert-pass-flags out of `vpn.data` terse output. Returns -1 if absent.
    // The line looks like: vpn.data:cert-pass-flags = 1, cipher = ..., ...
    function parsePassFlag(stdout) {
        var m = String(stdout).match(/cert-pass-flags\s*=\s*(\d+)/);
        return m ? parseInt(m[1], 10) : -1;
    }

    // Classify the result of an `up` attempt.
    // Returns "ok" | "needs-secret" | "error".
    // nmcli does NOT hang on a missing secret: it exits non-zero with a message
    // about not being able to ask without --ask. That is the "needs-secret"
    // case, which the UI surfaces distinctly from a real failure.
    function classifyUp(exitCode, output) {
        if (Number(exitCode) === 0) return "ok";
        var o = String(output || "");
        if (/cannot ask without|secrets were required|no secrets|not given in 'passwd-file'/i.test(o)
            || /password for '.*' not given/i.test(o)) {
            return "needs-secret";
        }
        return "error";
    }

    // Best-effort one-line error from nmcli output for display.
    function firstError(output) {
        var lines = String(output || "").split("\n");
        for (var i = 0; i < lines.length; i++) {
            var l = lines[i].trim();
            if (l && /error|warning|fail/i.test(l)) return l;
        }
        return lines.length ? lines[0].trim() : "";
    }
}

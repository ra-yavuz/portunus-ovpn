# portunus-ovpn

**A native KDE Plasma 6 panel widget for switching OpenVPN connections.**

Import, edit, remove and toggle .ovpn profiles from your panel. One active at a time by default. Drives NetworkManager: no second VPN daemon, no third-party PPA. Named after Portunus, the Roman god of keys, gates and doors.

> ## Disclaimer / no warranty
>
> This software toggles VPN connections, runs `nmcli` on your behalf, imports profile files (including private keys), and asks NetworkManager + KWallet to store key passphrases for you. It is provided **as is, without warranty of any kind**, express or implied, including but not limited to merchantability, fitness for a particular purpose, and noninfringement.
>
> By installing or running this software you accept that:
>
> - You alone are responsible for any damage to your hardware, data, network, or system.
> - The author(s) and contributors are **not liable** for any harm, data loss, security incident, traffic exposure, or other damages, however caused.
> - You are responsible for the contents of the .ovpn profiles you import. Importing a profile from an untrusted source can route your traffic through, and expose your traffic to, that party. Read what you import.
> - The "remember passphrase" feature stores your private-key passphrase in your per-user secret store (KWallet) via NetworkManager's standard secret-flag mechanism. Anyone with access to your unlocked session can use any VPN profile whose passphrase is remembered.
> - Multiple full-tunnel VPNs active simultaneously have undefined routing. The "allow multiple active" setting exists for split-tunnel combinations; the default (single-active) avoids the problem.
> - VPN connections fail. NetworkManager, OpenVPN servers, network paths, and your own host can all be the cause; this widget surfaces the failures it sees but cannot diagnose them for you.
>
> If you do not accept these terms, do not install or run this software.
>
> Full legal license: see [`LICENSE`](LICENSE) (MIT).

## What it does

- Lists every VPN-type NetworkManager connection in a popup off your panel.
- Per-row toggle to bring the VPN up or down.
- Single-active by default: toggling one on brings any other active VPN down first. A settings checkbox allows multiple active VPNs (useful for split-tunnel combos; full-tunnel collisions are on you).
- Import `.ovpn` files (NetworkManager handles inline certs/keys, tls-auth, etc.).
- Add a manual connection from explicit fields (host, port, proto, CA, cert, key, cipher, auth).
- Export an existing connection back to an `.ovpn` file.
- Remove a connection.
- Per-connection "Remember passphrase" toggle: flips the NetworkManager secret flag for the private-key passphrase to agent-owned, so it lives in KWallet and subsequent toggles connect without prompting.

## What it does not do

- Provide a VPN. It is a switcher for OpenVPN profiles you already have.
- Replace `nmcli`, NetworkManager, or KWallet. It is a panel UI on top of them.
- Configure routes, DNS, killswitches, or other advanced VPN policy. Edit the profile or the NetworkManager connection directly for that.
- Speak to the `openvpn3` Linux client. This widget uses the standard NetworkManager + `openvpn` (community 2.x) stack that ships with KDE.

## Requirements

- KDE Plasma 6 (tested on 6.6.4 / Ubuntu 26.04).
- `network-manager-openvpn` installed.
- A running NetworkManager secret agent (KWallet on KDE). Without one, the toggle will fail fast with "Key passphrase not stored"; first-time setup walks you through capturing the passphrase.

## Install

### From source (until packages exist)

```sh
git clone https://github.com/ra-yavuz/portunus-ovpn.git
cd portunus-ovpn
make dev          # installs to ~/.local/share/plasma/plasmoids/...
```

Then add the widget to your panel: right-click panel, **Add or Manage Widgets**, search for **portunus-ovpn**, drag it where you want it.

To remove:

```sh
make dev-uninstall
```

### System-wide

```sh
sudo make install
```

Drops files under `/usr/share/plasma/plasmoids/com.github.ra-yavuz.portunus-ovpn/`.

## Usage

1. Click the panel icon to open the popup.
2. **Import .ovpn**: pick a profile file. It is imported into NetworkManager.
3. **Add manually**: enter host, port, certs and keys (paths to files on disk).
4. **Toggle**: flip the per-row switch. The state colour reflects connecting / connected / off / error.
5. **Edit** (pencil icon): toggle "Remember passphrase". The first connect after enabling it will prompt KDE for the passphrase; tick remember when it does.
6. **Export** (disk icon): save the connection back to an `.ovpn` file.
7. **Remove** (bin icon): delete the NetworkManager connection.

### First connect on a freshly imported profile

NetworkManager does not prompt for the private-key passphrase when `nmcli` is driven non-interactively. The first time you toggle a profile on:

1. If "Remember passphrase" is on, KDE pops a passphrase dialog: enter it and tick **remember**. From then on, toggles connect without prompting.
2. If it is off, the toggle fails with "Key passphrase not stored". Either enable the toggle or supply the passphrase in another way (`nmcli connection up --ask`).

This is how NetworkManager secrets work; the widget surfaces the failure rather than hide it.

## Configuration

Right-click the panel widget, **Configure...**:

- **Allow multiple active VPNs** (default off). Off: single-active mode. On: each toggle is independent.
- **Refresh interval** (default 5 s): how often the widget polls `nmcli` for state changes.

## Building

```sh
make            # nothing to compile; just confirms layout
make dev        # install for current user via kpackagetool6
make run        # install + launch standalone via plasmawindowed
make deb        # build a .deb (requires debhelper)
make lint       # qmllint + shellcheck, if installed
```

## License

[MIT](LICENSE). Copyright 2026 Ramazan Yavuz.

## Contributing

Issues and pull requests welcome at https://github.com/ra-yavuz/portunus-ovpn.

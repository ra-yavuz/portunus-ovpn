#!/usr/bin/env bash
# Build a .deb without debhelper. Produces:
#   dist/portunus-ovpn_<version>_all.deb   KDE Plasma 6 panel widget
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION=$(sed -nE '1 s/^[^(]*\(([^)]+)\).*/\1/p' "$ROOT/debian/changelog")
[ -n "$VERSION" ] || { echo "could not parse version from debian/changelog" >&2; exit 1; }

PLUGIN_ID="com.github.ra-yavuz.portunus-ovpn"
PKG="$ROOT/dist/portunus-ovpn_${VERSION}_all"
DEB="$ROOT/dist/portunus-ovpn_${VERSION}_all.deb"

mkdir -p "$ROOT/dist"
rm -rf "$PKG" "$DEB"

mkdir -p "$PKG/DEBIAN" \
         "$PKG/usr/share/plasma/plasmoids/$PLUGIN_ID" \
         "$PKG/usr/share/doc/portunus-ovpn"

install -m 0644 "$ROOT/plasmoid/metadata.json" \
        "$PKG/usr/share/plasma/plasmoids/$PLUGIN_ID/metadata.json"
cp -r "$ROOT/plasmoid/contents" \
      "$PKG/usr/share/plasma/plasmoids/$PLUGIN_ID/contents"
install -m 0644 "$ROOT/README.md" "$PKG/usr/share/doc/portunus-ovpn/README.md"
install -m 0644 "$ROOT/LICENSE"   "$PKG/usr/share/doc/portunus-ovpn/copyright"

cat > "$PKG/DEBIAN/control" <<EOF
Package: portunus-ovpn
Version: ${VERSION}
Section: kde
Priority: optional
Architecture: all
Depends: network-manager (>= 1.40), network-manager-openvpn, plasma-workspace (>= 6.0)
Recommends: qml6-module-qtquick-controls, qml6-module-qtquick-dialogs, qml6-module-qtquick-layouts, qml6-module-org-kde-kirigami, qml6-module-org-kde-plasma-components, qml6-module-org-kde-plasma-extras, qml6-module-org-kde-plasma-plasmoid, qml6-module-org-kde-plasma-plasma5support, kwalletmanager
Maintainer: Ramazan Yavuz <yavuzramazan1994@gmail.com>
Homepage: https://github.com/ra-yavuz/portunus-ovpn
Description: KDE Plasma 6 panel widget for switching OpenVPN connections
 portunus-ovpn is a native KDE Plasma 6 panel widget that imports, edits,
 removes, exports and toggles OpenVPN connections through NetworkManager.
 One VPN can be active at a time by default; multiple-active mode is
 available for split-tunnel combinations.
 .
 The widget drives the standard nmcli + NetworkManager + KWallet stack
 that ships with KDE. There is no second VPN daemon, no third-party PPA,
 and no parallel secret store.
 .
 DISCLAIMER: provided AS IS, no warranty. Toggles VPN connections, runs
 nmcli on your behalf, imports profile files (including private keys),
 and asks NetworkManager + KWallet to store key passphrases for you. The
 author is not liable for any damage to hardware, data, network, traffic
 exposure, or security. You are responsible for the contents of the
 .ovpn profiles you import. See /usr/share/doc/portunus-ovpn/README.md
 for the full disclaimer.
EOF

: > "$PKG/DEBIAN/conffiles"
dpkg-deb --build --root-owner-group "$PKG" "$DEB"
echo "Built: $DEB"
ls -la "$ROOT/dist/"*.deb

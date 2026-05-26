import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    id: page

    // These aliases bind to the kcfg keys in config/main.xml.
    property alias cfg_allowMultipleActive: allowMultiple.checked
    property alias cfg_refreshIntervalSec: refreshInterval.value

    CheckBox {
        id: allowMultiple
        Kirigami.FormData.label: i18n("Multiple active VPNs:")
        text: i18n("Allow more than one VPN active at once")
    }

    Label {
        Layout.fillWidth: true
        Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        wrapMode: Text.Wrap
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        color: Kirigami.Theme.disabledTextColor
        text: i18n("Off (default): turning one VPN on turns the others off. Two full-tunnel VPNs active together fight over the default route, so leave this off unless you run split-tunnel profiles.")
    }

    SpinBox {
        id: refreshInterval
        Kirigami.FormData.label: i18n("Refresh interval (seconds):")
        from: 2
        to: 60
        stepSize: 1
    }
}

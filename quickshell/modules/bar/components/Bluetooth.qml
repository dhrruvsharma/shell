import qs.components
import qs.services as Services
import qs.Core

BarPill {
    z: 100
    text: bluetoothIcon
    horizontalPadding: 16
    maxWidth: 200
    opens: "bluetooth"
    // Upright, the glyph alone: a device name doesn't fit across.
    vLabel: ""

    readonly property string bluetoothIcon: {
        const adapter = Services.Bluetooth.defaultAdapter
        const device = Services.Bluetooth.activeDevice

        if (!adapter?.enabled)
            return String.fromCodePoint(0xF00B2)

        if (device)
            return String.fromCodePoint(0xF00B1)

        return Icons.bluetooth
    }
}

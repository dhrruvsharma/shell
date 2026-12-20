pragma Singleton
import QtQuick
import Quickshell

// Shared home output (Omarchy test branch).
// A persistent shell interface must not follow keyboard focus. Prefer the
// built-in display while it is connected; fall back to a surviving output
// during clamshell use. Quickshell.screens updates on output hotplug.
Singleton {
    id: root

    readonly property var screen: {
        const screens = Quickshell.screens;
        const internal = screens.find(s => /^(eDP|LVDS|DSI)(-|$)/i.test(s.name));
        return internal || screens[0] || null;
    }
    readonly property string name: root.screen ? root.screen.name : ""
}

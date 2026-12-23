import qs.components
import qs.services as Services

// Bar atom: an update glyph plus the pending-update count. Clicking toggles the
// UpdatesPanel popout. When everything is current it shows a check glyph, and
// a warning when it couldn't check (the panel says why).
BarPill {
    readonly property int n: Services.Updates.count
    readonly property string status: Services.Updates.status
    readonly property bool trouble: status === "failed" || status === "unavailable" || status === "partial"
    text: Services.Updates.upgrading ? "󰚰 …" : n > 0 ? "󰚰 " + n : trouble ? "󰀦" : status === "ok" ? "󰄬" : "󰚰"
    textColor: n > 0 || trouble ? Services.BarSettings.highlight : Services.BarSettings.ink
    horizontalPadding: 20
    opens: "updates"
}

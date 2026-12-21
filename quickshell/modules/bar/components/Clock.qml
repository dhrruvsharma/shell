import QtQuick
import qs.components
import qs.colors
import qs.services as Services

BarPill {
    id: pill

    // Monsoon water lens (Omarchy test branch).
    monsoonWaterLens: true

    readonly property bool active: Services.CalendarState.open

    text: Services.Time.format("d MMM • hh:mm AP")
    // Upright, on a standing bar: the hour over the minutes (12-hour, like
    // the full face; "hh" alone would count to 23).
    vIcon: Services.Time.format("hh AP").split(" ")[0]
    vLabel: Services.Time.format("mm")
    vIconSize: 14
    vLabelSize: 14
    cursorShape: Qt.PointingHandCursor
    // The calendar hangs from where the pill sits along the bar.
    opens: "calendar"
    opensArg: () => ({ pos: Services.BarLayout.along(pill, 0, 0), length: pill.vertical ? pill.height : pill.width })

    // Blend toward primary_container while the calendar is open so the pill and
    // its popup read as one connected surface. On the bar as one strip (or
    // floating) the calendar is a drawer of the strip itself: the clock is
    // only washed with the glyph colour there.
    color: !pill.active ? Services.BarSettings.atom : pill.flat ? Services.BarSettings.lit : Colors.primary_container
    textColor: pill.active && !pill.flat ? Colors.on_primary_container : Services.BarSettings.ink

    Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on textColor { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
}

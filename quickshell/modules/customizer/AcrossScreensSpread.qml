pragma ComponentBehavior: Bound
import QtQuick
import qs.services as Services

// Across Screens chapter (Omarchy test branch).
Spread {
    id: spread

    readonly property var home: Services.HomeOutput
    readonly property var choices: {
        const preferred = spread.home.preferredName;
        const options = [{ id: "", label: "Automatic" }];
        for (const output of spread.home.outputs) {
            if (output.name)
                options.push({ id: output.name, label: output.name });
        }
        if (preferred !== "" && !options.some(o => o.id === preferred))
            options.push({ id: preferred, label: preferred + " (disconnected)" });
        return options;
    }

    leftContent: Plate {
        chapter: 11
        title: "Across Screens"
        epigraph: "One desktop, across the screens you work on."
        figure: "Fig. 17."
        caption: "Connected displays in their current arrangement. Accent ink marks the active home display."

        AcrossScreensFigure {
            anchors.fill: parent
            focusKey: spread.focusKey
        }
    }

    Leaf {
        kicker: "§ 1"
        title: "Home display and edge triggers"
        intro: "Choose where the shared parts of the desktop live, and make the edges easier to reach when screens sit beside one another."
        spacing: 20

        Entry {
            width: parent.width
            key: "home"
            label: "Preferred home display"
            note: "Automatic favours the built-in display. Your chosen display is remembered; if it disappears, a connected display takes over until it returns."
            stacked: true

            Column {
                spacing: 6
                Flow {
                    width: parent.width
                    spacing: 16

                    Repeater {
                        model: spread.choices

                        InkChoice {
                            required property var modelData
                            width: implicitWidth
                            options: [modelData]
                            current: spread.home.preferredName
                            spacing: 0
                            onChosen: id => spread.home.setPreferred(id)
                        }
                    }
                }

                BookText {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: spread.home.name === "" ? "No connected display"
                        : "Active home: " + spread.home.name
                            + (spread.home.usingFallback ? " (temporary fallback)" : "")
                    color: BookStyle.accent
                    font.weight: Font.DemiBold
                }
            }
        }

        Entry {
            width: parent.width
            key: "edges"
            label: "Edge trigger width"
            note: "Original: 2 px. Comfortable: 10 px. Adaptive: 10 px where displays share an edge, 2 px elsewhere. A bar on the same edge always keeps the trigger at 2 px."
            stacked: true

            InkChoice {
                options: [
                    { id: "original", label: "Original" },
                    { id: "comfortable", label: "Comfortable" },
                    { id: "adaptive", label: "Adaptive" }
                ]
                current: spread.home.edgeMode
                spacing: 20
                onChosen: id => spread.home.setEdgeMode(id)
            }
        }

        Entry {
            width: parent.width
            label: "Shared on the home display"
            note: "Edge Line, Companion, their shared panels, and the traditional edge triggers live on one home display. They move to a surviving screen when needed."
            stacked: true
        }

        Entry {
            width: parent.width
            label: "Available on every bar"
            note: "The App Launcher, Settings and bar-widget popups open on the display you use. Media controls work with the same playback on any display. The App Launcher button can be shown or hidden in The Bar."
            stacked: true
        }

        Rule {
            width: parent.width
        }

        InkButton {
            width: implicitWidth
            text: "Reset multi-monitor settings"
            icon: "undo"
            quiet: true
            onClicked: {
                spread.home.reset();
                spread.home.setEdgeMode("original");
            }
        }
    }
}

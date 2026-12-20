pragma ComponentBehavior: Bound
import QtQuick
import qs.services as Services

// Chapter I: how things open, on hover or on a click: the launcher, the
// Notepad and configurable right-edge action from the screen's edges, and the
// panels of the bar's widgets; how long a widget waits under the pointer,
// and whether what opened on hover closes again once the pointer leaves.
Spread {
    id: spread

    // Notepad edge trigger (Omarchy test branch).
    // Configurable right-edge action (Omarchy test branch).

    readonly property var op: Services.Opening
    readonly property var modes: [{ id: "hover", label: "Hover" }, { id: "click", label: "Click" }]

    // Where the bar lies on an edge, that edge's strip opens on a click.
    function onBarNote(edge) {
        return Services.BarLayout.edge === edge ? " The bar is on this edge, so the strip there opens on a click either way." : "";
    }

    leftContent: Plate {
        chapter: 1
        title: "How Things Open"
        epigraph: "Some things come when you reach for them; others wait to be asked."
        figure: "Fig. 1."
        caption: ({
            launcher: "The launcher, from the left edge of the screen.",
            launcherStyle: "The launcher, from the left edge of the screen.",
            notes: "The Notepad, opened from the bottom edge.",
            github: spread.op.rightAction === "disabled" ? "The right edge is disabled." : spread.op.rightActionLabel + ", from the right edge.",
            rightAction: spread.op.rightAction === "disabled" ? "The right edge is disabled." : spread.op.rightActionLabel + ", from the right edge.",
            bar: "A panel from a widget on the bar.",
            barDelay: "A panel from a widget on the bar.",
            closeOnLeave: "A peek closes behind the pointer.",
            closeDelay: "A peek closes behind the pointer."
        })[spread.focusKey] ?? "Where things open from, and how. Point at one opposite to see it."

        OpeningFigure {
            anchors.fill: parent
            pointing: ["barDelay", "closeOnLeave", "closeDelay"].includes(spread.focusKey) ? "bar" : spread.focusKey === "launcherStyle" ? "launcher" : spread.focusKey === "rightAction" ? "github" : spread.focusKey
        }
    }

    Leaf {
        kicker: "§ 1"
        title: "Hover or click"
        intro: "What opens as soon as the pointer reaches it, and what waits for a click. Most panels opened on hover are peeks: they close when you leave them, unless you click into them. Launcher, Notepad and the alternative right-edge panels stay open until dismissed. In multi-monitor setups, Click may be more reliable than Hover on shared screen edges, as the pointer can easily cross into an adjacent display."
        spacing: 20

        Entry {
            width: parent.width
            key: "launcher"
            label: "The launcher"
            note: "From the left edge of the screen. SUPER+R opens it too." + spread.onBarNote("left")

            InkChoice {
                options: spread.modes
                current: spread.op.launcher
                onChosen: id => spread.op.setMode("launcher", id)
            }
        }

        Entry {
            width: parent.width
            key: "launcherStyle"
            label: "The launcher's form"
            note: "A wheel rolled out of the edge, the apps on its rim. A trie: the apps' names as a tree, a letter to a branch, that you walk down as you type. Or a card catalogue: a drawer to a letter, a card to an app. Ctrl+Tab in the launcher switches too."

            InkChoice {
                options: Services.LauncherStyle.styles
                current: Services.LauncherStyle.style
                onChosen: id => Services.LauncherStyle.setStyle(id)
            }
        }

        Entry {
            width: parent.width
            key: "notes"
            label: "The Notepad"
            note: "From the bottom edge. Stays open until dismissed." + spread.onBarNote("bottom")

            InkChoice {
                options: spread.modes
                current: spread.op.notes
                onChosen: id => spread.op.setMode("notes", id)
            }
        }

        Entry {
            width: parent.width
            key: "rightAction"
            label: "Right-edge action"
            note: "Choose what opens from the lower right edge on the home display."
            stacked: true

            Flow {
                width: parent.width
                spacing: 16

                Repeater {
                    model: spread.op.rightActions

                    InkChoice {
                        required property var modelData
                        width: implicitWidth
                        options: [modelData]
                        current: spread.op.rightAction
                        spacing: 0
                        onChosen: id => spread.op.setRightAction(id)
                    }
                }
            }
        }

        Entry {
            width: parent.width
            key: "github"
            label: "Right-edge activation"
            note: spread.op.rightAction === "disabled" ? "No trigger while disabled."
                : (spread.op.rightAction === "github" ? "GitHub retains its original hover peek."
                    : "This panel stays open until dismissed.") + spread.onBarNote("right")
            enabled: spread.op.rightAction !== "disabled"
            dim: spread.op.rightAction === "disabled"

            InkChoice {
                options: spread.modes
                current: spread.op.github
                onChosen: id => spread.op.setMode("github", id)
            }
        }

        Entry {
            width: parent.width
            key: "bar"
            label: "The bar's panels"
            note: "The calendar, the system, network, media and updates panels, from their widgets. The gear and the memory widget open theirs on a click."

            InkChoice {
                options: spread.modes
                current: spread.op.bar
                onChosen: id => spread.op.setMode("bar", id)
            }
        }

        Entry {
            width: parent.width
            key: "barDelay"
            label: "A widget waits"
            note: "How long the pointer rests on a widget before its panel opens, so sweeping across the bar opens nothing."
            controlWidth: 290
            dim: spread.op.bar !== "hover"

            InkSlider {
                from: 0
                to: 1000
                stepSize: 50
                unit: "ms"
                value: spread.op.barDelay
                onMoved: v => spread.op.setBarDelay(v)
            }
        }

        Entry {
            width: parent.width
            key: "closeOnLeave"
            label: "Peeks close behind you"
            note: "Hover peeks close when the pointer leaves; a click inside keeps them. This does not affect the launcher, Notepad or alternative right-edge panels."

            InkSwitch {
                checked: spread.op.closeOnLeave
                onToggled: spread.op.setCloseOnLeave(!spread.op.closeOnLeave)
            }
        }

        Entry {
            width: parent.width
            key: "closeDelay"
            label: "After"
            note: "Time to reach it from what opened it."
            controlWidth: 290
            dim: !spread.op.closeOnLeave

            InkSlider {
                from: 150
                to: 2000
                stepSize: 50
                unit: "ms"
                value: spread.op.closeDelay
                onMoved: v => spread.op.setCloseDelay(v)
            }
        }

        InkButton {
            icon: "restart_alt"
            text: "As they were"
            quiet: true
            onClicked: spread.op.reset()
        }

        // Isolated clipboard history (Omarchy test branch).
        Entry {
            width: parent.width
            label: "Clipboard history"
            note: "Collect copied text and images while the rice is running. Copies marked sensitive are ignored, but not every app marks secrets. Turn off before copying unmarked secrets. Existing entries remain until cleared in Clipboard Manager."
            dim: !Services.ClipboardHistory.inRice
            enabled: Services.ClipboardHistory.inRice

            InkSwitch {
                checked: Services.ClipboardHistory.inRice && Services.ClipboardHistory.historyEnabled
                onToggled: Services.ClipboardHistory.setEnabled(!Services.ClipboardHistory.historyEnabled)
            }
        }
    }
}

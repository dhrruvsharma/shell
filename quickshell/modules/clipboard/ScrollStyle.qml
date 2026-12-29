pragma Singleton
import QtQuick
import Quickshell
import qs.colors
import qs.services as Services
import qs.modules.customizer

// How the clipboard's scroll is made under each desktop theme ("" = none).
// Its paper, ink and type are the customizer book's (BookStyle: the same
// stationer supplies both); this is what the sheet is mounted on and wound
// round.
//
//   weave:  the cloth on the sheet's back, seen on the roll and round the
//           paper (files/scroll/cloth-<n>.png): 0 laid paper, 1 seigaiha
//           (waves), 2 shippo (circles), 3 damask, 4 a sky chart, 5 fanfold,
//           6 newsprint, 7 circuit, 8 canvas, 9 deco fans, 10 soundings,
//           11 scales
//   cloth:  its ground, figure and thread
//   mount:  how wide a strip of it runs down either side of the paper, px
//   prints: what's printed on the paper (print-<n>.png), if it isn't the
//           book's pattern
//   deckle: how ragged the paper's sides are, px; holes: tractor holes
//   stuff:  what the rods are: 0 lacquer, 1 wood, 2 metal, 3 a lit tube,
//           4 iron, 5 bone; `rod` its two tones
//   knob:   the finials: 0 button, 1 bell, 2 stepped, 3 ball and point,
//           4 bolt, 5 cap, 6 ball, 7 wheel; `knobR` x `knobLen` px
//   cord:   what it hangs by; `lit` ones shine
//   seal:   what's stamped on a clip as it's copied, and its shape: hanko
//           (a square seal), wax, tag (a rubber stamp) or tick
//
// A colour is a hex, a Colors name, or "accent", "accent2", "gold" or "ink"
// for the book's.
Singleton {
    id: root

    readonly property string themeId: BookStyle.themeId

    readonly property var makes: ({
        "": { weave: 2, cloth: ["primary_container", "primary", "primary"], figure: 0.42, thread: 0.8, mount: 0, stuff: 0, rod: ["surface_container_highest", "surface_container_highest"], knob: 0, knobTone: "primary", knobR: 11, knobLen: 20, gloss: 0.45, cord: "outline", seal: "tick" },
        hud: { weave: 7, cloth: ["#0b0f12", "accent", "accent"], figure: 0.55, thread: 0.9, mount: 0, stuff: 2, rod: ["#272d33", "#4a535c"], knob: 4, knobTone: "accent", knobR: 10, knobLen: 21, gloss: 0.7, cord: "accent", lit: true, seal: "tag", stamp: "COPIED" },
        terminal: { weave: 5, cloth: ["surface_container", "accent", "accent"], figure: 0.32, thread: 0, mount: 0, holes: true, prints: 6, stuff: 0, rod: ["#222522", "#222522"], knob: 7, knobTone: "#4a4f4a", knobR: 13, knobLen: 17, gloss: 0.3, cord: "outline", seal: "tag", stamp: "yanked" },
        cosmos: { weave: 4, cloth: ["#0c1230", "accent", "#ffffff"], figure: 0.8, thread: 0.95, mount: 0, stuff: 2, rod: ["#7f8aa0", "#c4cddc"], knob: 6, knobTone: "accent", knobR: 11, knobLen: 23, gloss: 0.9, cord: "accent", lit: true, seal: "wax", stamp: "✦" },
        zen: { weave: 0, cloth: ["surface_container_high", "on_surface", "accent"], figure: 0.35, thread: 0, mount: 0, stuff: 1, rod: ["#cbb691", "#b39a72"], knob: 0, knobTone: "#d6c4a3", knobR: 9, knobLen: 13, gloss: 0.15, cord: "outline_variant", seal: "tick" },
        xianxia: { weave: 2, cloth: ["#2c4a4a", "#7ea398", "#d2ad62"], figure: 0.75, thread: 1, mount: 13, stuff: 1, rod: ["#38190f", "#5e2c1b"], knob: 1, knobTone: "#7fb79d", knobR: 13, knobLen: 21, gloss: 0.75, cord: "#a33a30", seal: "hanko", stamp: "抄" },
        cyberpunk: { weave: 7, cloth: ["#090a13", "accent2", "accent"], figure: 0.75, thread: 1, mount: 0, stuff: 3, rod: ["accent", "accent"], glow: 1, knob: 5, knobTone: "#23252f", knobR: 9, knobLen: 18, gloss: 0.6, cord: "accent2", lit: true, seal: "tag", stamp: "複写" },
        wabisabi: { weave: 1, cloth: ["#33465a", "#9db0ba", "#bd965c"], figure: 0.72, thread: 0.9, mount: 13, stuff: 1, rod: ["#5a3b29", "#80593e"], knob: 1, knobTone: "#e9dec6", knobR: 13, knobLen: 21, gloss: 0.3, cord: "#7a6350", seal: "hanko", stamp: "写" },
        artdeco: { weave: 9, cloth: ["#15120d", "#4a3c22", "gold"], figure: 1, thread: 0.95, mount: 13, stuff: 2, rod: ["#a8812f", "#e2bf6b"], knob: 2, knobTone: "#d9b45a", knobR: 14, knobLen: 24, gloss: 0.9, cord: "#d9b45a", seal: "tag", stamp: "DUPLICATE" },
        gothic: { weave: 3, cloth: ["#4b1520", "#7d2a35", "#d0a850"], figure: 0.95, thread: 1, mount: 0, deckle: 4, stuff: 1, rod: ["#24160c", "#46301d"], knob: 3, knobTone: "#b48e3e", knobR: 13, knobLen: 34, gloss: 0.6, cord: "#6d1f28", seal: "wax", stamp: "✠" },
        newspaper: { weave: 6, cloth: ["#dfd8c5", "ink", "accent"], figure: 0.72, thread: 0, mount: 0, deckle: 2.5, stuff: 2, rod: ["#84878a", "#c6c9cc"], knob: 0, knobTone: "#2b2b2c", knobR: 12, knobLen: 18, gloss: 0.7, cord: "#b79b69", seal: "tag", stamp: "COPY" },
        wasteland: { weave: 8, cloth: ["#8d7d57", "#51462f", "#d99a2b"], figure: 1, thread: 1, mount: 0, deckle: 7, stuff: 4, rod: ["#5b5048", "#8d4d2b"], knob: 4, knobTone: "#73675c", knobR: 11, knobLen: 23, gloss: 0.3, cord: "#a49b8b", seal: "tag", stamp: "TAKEN" },
        observatory: { weave: 4, cloth: ["#14283c", "#b2945a", "#f5e9c6"], figure: 1, thread: 0.95, mount: 0, deckle: 1.5, stuff: 2, rod: ["#94743a", "#d6b469"], knob: 3, knobTone: "#cba85c", knobR: 13, knobLen: 33, gloss: 0.85, cord: "#35597a", seal: "wax", stamp: "☉" },
        abyss: { weave: 10, cloth: ["#04161f", "accent2", "accent"], figure: 0.7, thread: 0, mount: 0, stuff: 2, rod: ["#36464e", "#76909a"], knob: 7, knobTone: "#8aa3ab", knobR: 12, knobLen: 16, gloss: 0.65, cord: "accent2", lit: true, seal: "tag", stamp: "LOGGED" },
        devaloka: { weave: 3, cloth: ["#7c1d15", "#c9741d", "#f0c35a"], figure: 0.9, thread: 1, mount: 15, stuff: 0, rod: ["#8f1f16", "#8f1f16"], knob: 3, knobTone: "#dba33a", knobR: 13, knobLen: 33, gloss: 0.8, cord: "#e0762c", seal: "hanko", stamp: "श्री" },
        siege: { weave: 3, cloth: ["accent", "accent2", "accent2"], ground: 0.5, figure: 0.3, thread: 0.7, mount: 0, deckle: 5, stuff: 1, rod: ["#33231a", "#5a3e28"], knob: 3, knobTone: "#7b7f85", knobR: 13, knobLen: 34, gloss: 0.5, cord: "#a58a5b", seal: "wax", stamp: "✠" },
        sekiro: { weave: 2, cloth: ["#3a0f12", "#8a3128", "gold"], figure: 0.8, thread: 0.9, mount: 13, stuff: 0, rod: ["#17120f", "#17120f"], knob: 1, knobTone: "#bd964c", knobR: 13, knobLen: 20, gloss: 0.85, cord: "#8e1f1c", seal: "hanko", stamp: "写" },
        grimoire: { weave: 11, cloth: ["#160f14", "accent", "accent2"], figure: 0.42, thread: 0.4, mount: 0, deckle: 6, stuff: 5, rod: ["#d9ccaf", "#8f7c57"], knob: 3, knobTone: "#d3c5a5", knobR: 12, knobLen: 33, gloss: 0.35, cord: "#6a4632", seal: "wax", stamp: "☽" }
    })

    readonly property var make: root.makes[root.themeId] ?? root.makes[""]

    function tone(c) {
        switch (c) {
        case "accent":
            return Services.DesktopTheme.accentOf(root.themeId);
        case "accent2":
            return Services.DesktopTheme.accent2Of(root.themeId);
        case "gold":
            return Qt.color(BookStyle.b.gold ?? "#d2a94f");
        case "ink":
            return BookStyle.ink;
        default:
            return Qt.color(String(c).startsWith("#") ? c : Colors[c]);
        }
    }

    // What's printed on the paper: 1 dots, 2 scanlines, 3 stars, 4 rain,
    // 5 a sonar's rings, 6 fanfold bands.
    readonly property int prints: root.make.prints ?? ({ dots: 1, scanlines: 2, stars: 3, rain: 4, sonar: 5 })[BookStyle.b.pattern ?? ""] ?? 0

    // How each stuff's grain runs: how close across and along the rod, and
    // where in it the one tone turns to the other (see shaders/scroll.frag).
    readonly property vector4d rodGrain: [
        Qt.vector4d(1, 1, 2, 3),            // lacquer: none
        Qt.vector4d(0.55, 18.8, 0.36, 0.66),// wood
        Qt.vector4d(35, 0.01, 0, 1.2),      // metal, turned on a lathe
        Qt.vector4d(1, 1, 2, 3),            // a tube
        Qt.vector4d(3.5, 3.5, 0.4, 0.62),   // iron, rusting
        Qt.vector4d(1.5, 24.6, 0.5, 0.8)    // bone
    ][root.make.stuff]

    function _alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // `make.ground` takes a cloth dyed in the accent down to a shade of it.
    readonly property color clothA: {
        const c = root.tone(root.make.cloth[0]);
        const g = root.make.ground ?? 1;
        return Qt.rgba(c.r * g, c.g * g, c.b * g, 1);
    }
    readonly property color clothB: root._alpha(root.tone(root.make.cloth[1]), root.make.figure)
    readonly property color clothC: root._alpha(root.tone(root.make.cloth[2]), root.make.thread)
    readonly property color rodA: root.tone(root.make.rod[0])
    readonly property color rodB: root.tone(root.make.rod[1])
    readonly property color knobTone: root.tone(root.make.knobTone)
    readonly property color cord: root.tone(root.make.cord)
    readonly property bool lit: root.make.lit === true

    // The sections' ribbons: the one it's open at, and the others, of the
    // cloth they hang over, paler.
    readonly property color ribbonOn: BookStyle.ribbon
    readonly property color ribbonOff: Qt.tint(root.clothA, BookStyle.lightPaper ? root._alpha(BookStyle.paper, 0.42) : root._alpha(BookStyle.ink, 0.24))

    // Emptying the history.
    readonly property color warn: BookStyle.readable("#b3342b", BookStyle.paper, 3.4)

    // Seals are cut in vermilion, wax is a deeper red; a rubber stamp takes
    // the accent. All readable on the paper.
    readonly property color sealTone: root.make.seal === "hanko" ? "#b5382a"
        : root.make.seal === "wax" ? (["cosmos", "grimoire"].includes(root.themeId) ? root.tone("accent") : root.themeId === "observatory" ? "#2f5878" : "#9b2322")
        : BookStyle.accent

    // ── Words ────────────────────────────────────────────────────────────────
    readonly property var words: ({
        search: { "": "Search clipboard", hud: "Search the loot", terminal: "grep -i …", cosmos: "Search the log", zen: "search", xianxia: "寻 · seek in the scroll", cyberpunk: "Query // 検索", wabisabi: "探す · search", artdeco: "Which memorandum?", gothic: "Seek, and ye shall find", newspaper: "Search the cuttings", wasteland: "Dig through the pile", observatory: "Search the notes", abyss: "Search the ship's log", devaloka: "खोज · search the leaves", siege: "Search the dispatches", sekiro: "探 · search the scroll", grimoire: "Which whisper?" },
        empty: { "": "Nothing copied yet", hud: "No loot yet", terminal: "clipboard: empty", cosmos: "No transmissions logged", zen: "nothing yet", xianxia: "空 · The scroll is blank", cyberpunk: "Buffer empty // 空", wabisabi: "余白 · a blank page", artdeco: "No memoranda on file", gothic: "Not a word is written here", newspaper: "Nothing to report", wasteland: "Picked clean", observatory: "No notes tonight", abyss: "The log is blank", devaloka: "The leaves are blank", siege: "No dispatches", sekiro: "白紙 · A blank scroll", grimoire: "The page is silent" },
        none: { "": "No matches", hud: "Item not found", terminal: "no matches", cosmos: "Nothing on the scanners", zen: "nothing here", xianxia: "无 · It isn't written here", cyberpunk: "No hits // 該当なし", wabisabi: "無 · nothing", artdeco: "No such memorandum", gothic: "It is written nowhere", newspaper: "No such cutting", wasteland: "Nothing worth keeping", observatory: "No such star", abyss: "No contact", devaloka: "Not on these leaves", siege: "No such dispatch", sekiro: "無 · Nothing but ash", grimoire: "No such spell" }
    })

    function word(key) {
        return root.words[key][root.themeId] ?? root.words[key][""];
    }
}

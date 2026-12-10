pragma Singleton
import QtQuick
import Quickshell
import qs.modules.desktoptheme
import qs.modules.lock.themes.devaloka
import qs.modules.lock.themes.observatory
import qs.services as Services

// Palette, type and lore for the Grimoire desktop theme and its "Summoning"
// lock screen: the wallpaper's colour as witchfire beside bone (services/
// DesktopTheme.qml accentOf/accent2Of, tone "witchfire"), ink, black
// vellum, black wax, dried blood and ash; the hours of the planets as the
// old books of magic reckon them (the Heptameron, the Key of Solomon): the
// day from sunrise to sunset and the night from sunset to sunrise, each cut
// into twelve hours, every hour ruled by one of the seven planets in the
// Chaldean order and the first hour of each day by the planet the day is
// named for, with the works the books bid a magician do in it; the moon's
// age (Sky, the Observatory's almanac) and the witching hour; and the
// circles of the art for the shared lock level. XP is souls.
Singleton {
    id: root

    // Type: a sharp gothic for the display, a book face for the text,
    // Metamorphous's uncial for words of power, and Noto's symbols for the
    // planets' signs.
    readonly property string display: "Pirata One"
    readonly property string book: "Spectral"
    readonly property string caps: "Spectral SC"
    readonly property string arcane: "Metamorphous"
    readonly property string symbols: "Noto Sans Symbols"

    // ── Colours ─────────────────────────────────────────────────────────
    // The theme's accents: the witchfire, and bone. (On a light scheme the
    // bone is the dark of old ink; what's drawn on the dark itself, the
    // lock and the power menu, takes `boneLight`.)
    readonly property color witchfire: Services.DesktopTheme.accentOf("grimoire")
    readonly property color bone: Services.DesktopTheme.accent2Of("grimoire")
    // The flame's heart, nearly white, and its foot, nearly black.
    readonly property color flameHi: Qt.hsla(hueOf(witchfire), 0.95, 0.84, 1)
    readonly property color flameDeep: Qt.hsla(hueOf(witchfire), 0.8, 0.2, 1)
    readonly property color boneLight: "#e9dfca"
    readonly property color boneDim: "#a0968a"
    readonly property color ink: "#0a0809"
    // Black vellum, the Black Hours' leaves: written on in bone and gold.
    readonly property color vellum: "#141012"
    readonly property color vellumHi: "#211a1d"
    readonly property color wax: "#100e10"
    readonly property color blood: "#7c1416"
    readonly property color bloodHi: "#b02428"
    readonly property color ash: "#8b857f"
    readonly property color danger: "#ff5b47"

    function alpha(c, x) {
        const q = Qt.color(c);
        return Qt.rgba(q.r, q.g, q.b, x);
    }

    function hueOf(c) {
        return Math.max(0, Qt.color(c).hslHue);
    }

    // A sign as text, never as a coloured emoji.
    function glyph(g) {
        return g + String.fromCharCode(0xFE0E);
    }

    function cap(s) {
        return s.length > 0 ? s.charAt(0).toUpperCase() + s.slice(1) : s;
    }

    // 3687 -> "3,687".
    function count(n) {
        return String(Math.max(0, Math.round(n))).replace(/\B(?=(\d{3})+(?!\d))/g, ",");
    }

    readonly property var ordinals: ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth", "eleventh", "twelfth"]

    // ── The hours of the planets ────────────────────────────────────────
    // In the Chaldean order, slowest first: each hour is ruled by the next
    // one down the list, round and round.
    readonly property var planets: [
        { name: "Saturn", the: "Saturn", glyph: glyph("♄"), metal: "lead", works: "bindings, curses and the dead" },
        { name: "Jupiter", the: "Jupiter", glyph: glyph("♃"), metal: "tin", works: "riches, honour and favour" },
        { name: "Mars", the: "Mars", glyph: glyph("♂"), metal: "iron", works: "war, wrath and enmity" },
        { name: "Sun", the: "the Sun", glyph: glyph("☉"), metal: "gold", works: "power, glory and fortune" },
        { name: "Venus", the: "Venus", glyph: glyph("♀"), metal: "copper", works: "love, beauty and friendship" },
        { name: "Mercury", the: "Mercury", glyph: glyph("☿"), metal: "quicksilver", works: "knowledge, eloquence and secrets" },
        { name: "Moon", the: "the Moon", glyph: glyph("☽"), metal: "silver", works: "visions, journeys and dreams" }
    ]
    // The planet each weekday is named for (Sunday first), as an index
    // into `planets`: it rules the day's first hour.
    readonly property var dayRulers: [3, 6, 2, 5, 1, 4, 0]

    // The planetary hour at `date`: which of the day's 24 it is (0..11 from
    // sunrise, 12..23 from sunset), its ruler and how far through it `date`
    // is, and the magical day it falls in (sunrise to sunrise: before dawn
    // it's still yesterday's night), with that day's ruler, its sunrise,
    // sunset and the next sunrise. Where the sun doesn't rise or set, the
    // hours are kept a minute long at least.
    function hourAt(date) {
        const t = date.getTime();
        const day = new Date(date.getFullYear(), date.getMonth(), date.getDate(), 12);
        let ev = Deva.sunEvents(day);
        if (t < ev.rise.getTime()) {
            day.setDate(day.getDate() - 1);
            ev = Deva.sunEvents(day);
        }
        const next = new Date(day.getFullYear(), day.getMonth(), day.getDate() + 1, 12);
        const rise = ev.rise.getTime(), set = ev.set.getTime(), rise2 = Deva.sunEvents(next).rise.getTime();
        const daytime = t < set;
        const from = daytime ? rise : set;
        const span = Math.max(60000, ((daytime ? set : rise2) - from) / 12);
        const k = Math.max(0, Math.min(11, Math.floor((t - from) / span)));
        const index = (daytime ? 0 : 12) + k;
        const dayRuler = dayRulers[day.getDay()];
        return {
            index: index,
            daytime: daytime,
            ruler: (dayRuler + index) % 7,
            dayRuler: dayRuler,
            weekday: day.getDay(),
            frac: Math.max(0, Math.min(1, (t - from - k * span) / span)),
            start: new Date(from + k * span),
            end: new Date(from + (k + 1) * span),
            rise: new Date(rise),
            set: new Date(set),
            nextRise: new Date(rise2)
        };
    }

    // The ruler of the hour `index` (0..23) of a day ruled by `dayRuler`.
    function rulerOf(dayRuler, index) {
        return (dayRuler + index) % 7;
    }

    // "the fifth hour of the night"
    function hourName(h) {
        return "the " + ordinals[h.index % 12] + " hour of the " + (h.daytime ? "day" : "night");
    }

    // ── The moon ────────────────────────────────────────────────────────
    // Its age (days since new), how much of it is lit, whether it's
    // growing, and the phase's name.
    function moonAt(date) {
        const m = Sky.moon(date);
        return { age: m.age, illum: m.illum, waxing: m.waxing, name: Sky.phaseName(m) };
    }

    // ── The witching hour ───────────────────────────────────────────────
    // Midnight to one: "It is the witching hour"; otherwise how long until
    // it strikes, to the minute.
    function witching(date) {
        if (date.getHours() === 0)
            return "It is the witching hour";
        const next = new Date(date.getFullYear(), date.getMonth(), date.getDate() + 1, 0, 0, 0);
        const mins = Math.ceil((next - date) / 60000);
        const h = Math.floor(mins / 60), m = mins % 60;
        return "The witching hour strikes in " + (h > 0 ? h + " h " : "") + m + " m";
    }

    // "Wednesday, the 10th of December"
    function date(d) {
        return Qt.formatDate(d, "dddd") + ", the " + Clocks.ordinal(d.getDate()) + " of " + Qt.formatDate(d, "MMMM");
    }

    // ── Words ───────────────────────────────────────────────────────────
    readonly property string userName: Quickshell.env("USER") || "magus"
    readonly property string motto: "Memento mori."

    // The circles of the art, by lock level (thresholds as LockStats'
    // ranks).
    readonly property var ranks: [
        [1, "Initiate"], [3, "Acolyte"], [5, "Hedge-witch"], [8, "Diviner"], [12, "Hexer"], [16, "Warlock"],
        [20, "Sorcerer"], [25, "Necromancer"], [30, "Magus"], [40, "Archmage"], [50, "Lich"]
    ]

    function rank(level) {
        let name = ranks[0][1];
        for (let i = 0; i < ranks.length; i++)
            if (level >= ranks[i][0])
                name = ranks[i][1];
        return name;
    }
}

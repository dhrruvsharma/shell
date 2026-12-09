pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
import Quickshell
import qs.services
import qs.colors
import qs.components
import qs.modules.lock
import qs.settings

// Wallpaper picker (SUPER+W, `qs ipc call wallpaper toggle|wallhaven`): a
// deck of swatch cards.
//
// Every wallpaper is a paint-chip card (SwatchCard) dressed in the colour
// scheme it would give the desktop, read with matugen as a dry run
// (services/WallpaperSwatches): the card is the scheme's surface, its text
// the on-surface, its strip of chips the roles with their hex codes. The
// cards are held fanned out like a hand along the foot of the screen;
// behind them the whole screen previews the card in front at full size,
// and the picker's own accents take on its colours, so browsing is trying
// each wallpaper on.
//
// Sources: Local (the wallpaper folder), Favourites (the hearted ones),
// Wallhaven (search results fetched page by page as you reach the end;
// setting one downloads it first; their cards wear the colours Wallhaven
// reports for the image) and Wallpaper Engine (services/WorkshopWallpapers):
// the ones installed from Steam, drawn live by linux-wallpaperengine, or the
// Steam Workshop to browse, where setting one subscribes to it and waits
// for Steam to download it (I switches between the two). Local cards sort by name, by colour (round the
// hue wheel: the deck becomes a spectrum) or newest first. The ribbon under
// the header is the whole deck in colour: hover for a glimpse, click or
// drag to go there. The gear opens the settings: the wallpaper folder
// (~/Pictures/wallpapers by default) and a Wallhaven API key.
//
// The live preview (the play button, or V; kept in settings.json) plays
// videos and animated GIF/WebP wallpapers in the preview and in the card
// in front, instead of a still of them.
//
// Two looks (SettingsConfig.wallpaperPickerDesign, the gear's settings, or
// D): the deck above, or the fan, after skwd-wall's: blades of whole
// wallpapers opening from a numbered dial on the screen's edge (FanHub;
// on the right by default, drag it anywhere along the edge, double-click
// it to send it back; the fan opens towards the middle of the screen),
// each a slit onto its wallpaper at full-screen size (FanWedge), the one in
// front widest and the rest narrowing towards the dial's sides; browsing
// turns the fan. Or the carousel: cards of whole wallpapers round a ring
// seen in perspective, the one in front flat in the middle, the rest
// turning away round its sides and sinking, darker, behind it (after
// Wallestile's 3D layout); browsing turns the ring.
//
// Choosing (SettingsConfig.wallpaperChoice): "grow" — a card leaves the
// hand for the middle of the screen while the rest of the hand is put
// away, lights up as it's set, then its picture grows into the wallpaper
// and the picker goes, over the wallpaper itself (in the fan, the blade in
// front opens over the screen); a Wallhaven result waits in the middle
// while it downloads (Esc sends it back to the deck). "transition" — the
// picker closes first and the wallpaper is set as it's gone, so its
// transition plays in plain view (one still to download keeps the picker
// open, its progress showing, till it's in; Esc stops waiting).
// "stay" — set straight away, the picker stays open for more browsing.
//
// Keys: ←→ (↑↓) browse, Home/End, PgUp/PgDn, R a random card, Enter set, F
// favourite, S sort, Space peek (hold, or tap to keep: the deck steps aside
// for a clear look), V live preview, D next look (deck, fan, carousel),
// Tab next source, / search
// (Wallhaven, the Workshop), I installed/Workshop (Wallpaper Engine), Esc
// close. Mouse: wheel or drag anywhere to browse (up and down in the fan;
// dragging its dial moves it along the edge),
// click a card or blade to bring it to the front, click the front card (or
// double-click any) to set it, click the picture itself to peek.
//
// Loaded per opening (shell.qml's wallpaperLoader) and destroyed once
// closed, so its pictures don't stay in memory. Every opening starts on
// the wallpaper on screen, in Local, with a blank Wallhaven search; the
// sort order is kept for the session.
Item {
    id: window

    readonly property string srcDir: "file://" + WallpaperEngine.dir
    property bool settingsOpen: false

    // ── What's in the deck ───────────────────────────────────────────────
    // Source: "local", "favorites", "wallhaven" or "engine".
    property string mode: "local"
    readonly property var modes: ["local", "favorites", "wallhaven", "engine"]
    readonly property bool favoritesOnly: mode === "favorites"
    // The wallpaper folder's files (Local and Favourites).
    readonly property bool localFiles: mode === "local" || mode === "favorites"
    readonly property bool wallhaven: mode === "wallhaven"
    readonly property bool engine: mode === "engine"
    // Wallpaper Engine's two halves: "installed" or "workshop".
    property string engineSource: "installed"
    readonly property bool workshop: engine && engineSource === "workshop"
    // Results from the internet, a page at a time.
    readonly property bool online: wallhaven || workshop
    readonly property string sort: WallpaperSwatches.sort
    readonly property var sorts: ["name", "colour", "newest"]

    // Every local wallpaper as listed: [{ fileName, fileUrl, modified, size,
    // video }] (a video's picture is a frame of it: pictureOf()).
    property var allWallpapers: []
    // ...in the chosen order (set by resort(): the colour sort waits for
    // the colours rather than reshuffling as each one is read).
    property var sortedWallpapers: []
    // Installed Wallpaper Engine wallpapers (those linux-wallpaperengine
    // can draw), as cards: { fileName: id, fileUrl, title, engine }.
    readonly property var engineWallpapers: WorkshopWallpapers.installed.filter(w => w.drawable).map(w => ({
                fileName: w.id,
                fileUrl: "file://" + w.preview,
                title: w.title,
                modified: new Date(w.modified * 1000),
                engine: w
            }))
    readonly property var displayedWallpapers: {
        if (wallhaven)
            return Wallhaven.onlineWallpapers.map(w => ({ fileName: w.id, fileUrl: w.thumbUrl, fullUrl: w.fullUrl, resolution: w.resolution, colors: w.colors ?? [], favorites: w.favorites ?? 0, fileSize: w.fileSize ?? 0, item: w }));
        if (workshop)
            return WorkshopWallpapers.results.map(w => ({ fileName: w.id, fileUrl: w.preview, fullUrl: w.full || "", title: w.title, resolution: w.resolution, favorites: w.favorited, fileSize: w.size, workshop: w }));
        if (engine)
            return engineWallpapers;
        if (!favoritesOnly)
            return sortedWallpapers;
        const favs = WallpaperFavorites.favorites;
        return sortedWallpapers.filter(w => favs.indexOf(w.fileName) >= 0);
    }
    // Local file names, for "already saved" checks on Wallhaven results.
    readonly property var localNames: {
        const set = {};
        for (const w of allWallpapers)
            set[w.fileName] = true;
        return set;
    }
    // The last Wallhaven result a download was started for (for "retry").
    property string lastDownload: ""

    readonly property int count: displayedWallpapers.length
    property int currentIndex: -1
    readonly property var currentEntry: currentIndex >= 0 && currentIndex < count ? displayedWallpapers[currentIndex] : null
    readonly property string currentName: currentEntry ? currentEntry.fileName : ""
    readonly property string activeName: WallpaperEngine.current.split("/").pop()
    // The wallpaper on screen is a Wallpaper Engine one (its name: its id).
    readonly property bool activeEngine: WallpaperEngine.kind(WallpaperEngine.current) === "engine"
    // The card in front, kept across re-sorts and filtering.
    property string frontName: ""
    property bool modeChanging: false

    // ── The look, and what choosing does ────────────────────────────────
    // "deck" (the hand of swatch cards), "fan" (blades from a hub) or
    // "carousel" (cards round a ring in 3D).
    readonly property var designs: ["deck", "fan", "carousel"]
    readonly property string design: designs.indexOf(SettingsConfig.wallpaperPickerDesign) >= 0 ? SettingsConfig.wallpaperPickerDesign : "deck"
    readonly property bool fan: design === "fan"
    readonly property bool carousel: design === "carousel"
    // Each look's name and glyph (the header, the hints).
    readonly property var designNames: ({ deck: "deck", fan: "fan", carousel: "carousel" })
    readonly property var designIcons: ({ deck: "style", fan: "pie_chart", carousel: "view_carousel" })
    readonly property string nextDesign: designs[(designs.indexOf(design) + 1) % designs.length]
    // "grow", "transition" or "stay" (see the top).
    readonly property string choiceStyle: SettingsConfig.wallpaperChoice
    // "transition": the wallpaper to set once the picker has gone.
    property string pendingSet: ""
    // "transition": the remote entry whose download the picker waits for
    // before it goes (null the rest of the time).
    property var leaving: null

    // ── The hand ─────────────────────────────────────────────────────────
    // Design pixels scale with the screen (1920×1200 is 1).
    readonly property real u: Math.max(0.6, Math.min(width / 1920, height / 1200))
    // The deck's position: the index in front, fractional while it moves.
    property real pos: 0
    // Cards (blades) shown on each side of the one in front, and the slots
    // that show them (two spare: a slot changes card only out of sight).
    readonly property int side: fan ? 9 : 7
    readonly property int slots: 2 * side + 3
    readonly property real cardW: 212 * u
    readonly property real cardH: gauge.implicitHeight
    // The cards turn round a pivot far below the screen, like a hand.
    readonly property real pivotX: width / 2
    readonly property real pivotY: height + 1650 * u
    readonly property real handR: pivotY - (height - 196 * u)
    readonly property real lift: 66 * u
    readonly property real frontScale: 1.22
    // Angles between the front card and its neighbours, and the rest.
    readonly property real step1: 204 * u / handR
    readonly property real stepN: 132 * u / handR
    // Top of the card in front, at rest.
    readonly property real frontTop: pivotY - handR - lift - cardH * frontScale / 2

    // ── The fan ──────────────────────────────────────────────────────────
    // The hub on the screen's edge, the blades opening from it towards the
    // middle of the screen: the one in front widest (on the right edge,
    // its edges leave the screen's top and bottom on the far left), each of
    // the rest about two thirds of the one before, the last reaching
    // nearly square to the way the fan faces.
    //
    // The hub rides a track round the screen, 66 px in from the sides and
    // the foot and below the head at the top; it's dragged anywhere along
    // it, and its place is kept (SettingsConfig.wallpaperFanHubX/Y,
    // fractions of the screen, put back on the track).
    readonly property real hubInset: 66 * u
    readonly property real hubTop: 210 * u
    // The dial's radius (FanHub's size), to keep things clear of it.
    readonly property real hubR: 59 * u
    property bool hubDragging: false
    property real hubDragX: 0
    property real hubDragY: 0
    readonly property point hubAt: hubDragging ? hubTrack(hubDragX, hubDragY)
        : hubTrack(SettingsConfig.wallpaperFanHubX * width, SettingsConfig.wallpaperFanHubY * height)
    property real hubX: hubAt.x
    property real hubY: hubAt.y
    // The way the fan faces, at the middle of the screen (radians from
    // leftward, positive down, as the blades' rays: 0 on the right edge).
    readonly property real fanAim: Math.atan2(height / 2 - hubY, hubX - width / 2)
    readonly property real fanMax: 88 * Math.PI / 180
    readonly property real fanFocus: Math.min(0.6 * fanMax, Math.atan(0.55 * Math.min(width, height) / Math.max(1, rayLength(fanAim))))
    readonly property real fanRatio: 0.68
    // Dragging this far turns the fan by a blade.
    readonly property real fanPitch: 110 * u
    // Open while the picker is (folded into a line through the hub while
    // it's dealt, or for a peek).
    readonly property real fold: deal * (1 - peek)
    // The blade in front opening over the whole screen as it's chosen.
    property real fanOpen: 0
    // The caption and the buttons sit at the foot on the left, or on the
    // right with the hub low on the left half, and keep clear of a hub
    // low on their side.
    readonly property bool footRight: hubY > height * 0.55 && hubX < width / 2
    readonly property real footRoom: Math.max(160 * u, Math.min(width * 0.5,
        hubY > height * 0.55 ? (footRight ? width - hubX : hubX) - hubR - 72 * u : width))

    // Moving the hub smoothly while it's dragged (it jumps when the
    // pointer crosses to another side of the track).
    Behavior on hubX {
        enabled: window.hubDragging
        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }
    Behavior on hubY {
        enabled: window.hubDragging
        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }

    // The point of the hub's track nearest (x, y).
    function hubTrack(x, y) {
        const l = hubInset, r = Math.max(l, width - hubInset);
        const t = Math.min(hubTop, height / 2), b = Math.max(t, height - hubInset);
        x = Math.max(l, Math.min(r, x));
        y = Math.max(t, Math.min(b, y));
        const dl = x - l, dr = r - x, dt = y - t, db = b - y;
        const m = Math.min(dl, dr, dt, db);
        if (m === dr)
            return Qt.point(r, y);
        if (m === dl)
            return Qt.point(l, y);
        if (m === db)
            return Qt.point(x, b);
        return Qt.point(x, t);
    }

    // How far a ray from the hub goes before it leaves the screen.
    function rayLength(a) {
        const dx = -Math.cos(a), dy = Math.sin(a);
        let t = 1e9;
        if (dx < -1e-6)
            t = Math.min(t, hubX / -dx);
        else if (dx > 1e-6)
            t = Math.min(t, (width - hubX) / dx);
        if (dy < -1e-6)
            t = Math.min(t, hubY / -dy);
        else if (dy > 1e-6)
            t = Math.min(t, (height - hubY) / dy);
        return t;
    }

    // Keeps the hub where it was let go.
    function placeHub() {
        if (!hubDragging)
            return;
        const p = hubTrack(hubDragX, hubDragY);
        SettingsConfig.wallpaperFanHubX = p.x / Math.max(1, width);
        SettingsConfig.wallpaperFanHubY = p.y / Math.max(1, height);
        hubDragging = false;
    }

    // The ray `t` blades from the middle of the one in front (its edges
    // are at ±0.5), in radians from the way the fan faces (fanAim),
    // negative anticlockwise.
    function fanAngle(t) {
        const a = Math.abs(t);
        const F = fanFocus, M = fanMax;
        let r = a <= 0.5 ? 2 * F * a : F + (M - F) * (1 - Math.pow(fanRatio, a - 0.5)) / (1 - Math.pow(fanRatio, side));
        r = Math.min(r, M);
        if (fanOpen > 0) {
            // The one in front widens to the whole half-turn, the rest
            // squeezed into what's left of it.
            const Fo = F + (M - F) * fanOpen;
            r = a <= 0.5 ? r * Fo / F : Fo + (r - F) * (M - Fo) / (M - F);
        }
        return (t < 0 ? -1 : 1) * r * fold;
    }

    // ── The carousel ─────────────────────────────────────────────────────
    // Cards round a ring of radius ringR, a card every ringStep, seen from
    // ringFocal in front of the ring's front: the one in front flat in the
    // middle, the others turning away round its sides, the ring's back
    // half sinking (ringSink of its depth) behind and below it. The card
    // in front has the screen's shape, so choosing it is a plain zoom.
    readonly property real ringCardW: 520 * u
    readonly property real ringCardH: ringCardW * height / Math.max(1, width)
    readonly property real ringR: 1020 * u
    readonly property real ringStep: 2 * Math.PI / 15
    readonly property real ringFocal: 2.5 * ringR
    readonly property real ringSink: 0.34
    readonly property real ringCX: width / 2
    readonly property real ringCY: height * 0.47
    // Dragging this far turns the ring by a card.
    readonly property real ringPitch: 200 * u
    // The card in front opening over the whole screen as it's chosen.
    property real ringOpen: 0

    // The preview behind shows this entry's picture (so the blade in front
    // can give way to it: it's sharper, or moving).
    function backdropShows(entry) {
        if (!entry || !backdrop.ready)
            return false;
        const src = String(backdrop.front.source);
        return src !== "" && (src === pictureOf(entry) || src === (entry.fullUrl ?? ""));
    }

    // ── Choreography, 0..1 ───────────────────────────────────────────────
    property real shown: 0
    // The cards being dealt (they rise from below, the middle first).
    property real deal: 0
    readonly property bool closing: closeAnim.running
    // Peeking: the deck steps aside for a clear view of the wallpaper.
    property bool peekHeld: false
    property bool peekKept: false
    property real peekPressedAt: 0
    property real peek: peekHeld || peekKept ? 1 : 0

    Behavior on peek {
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }

    // ── The live preview ─────────────────────────────────────────────────
    readonly property bool live: SettingsConfig.wallpaperLivePreview
    // Anything in the deck that moves (the toggle shows only then).
    readonly property bool hasMotion: engine ? !workshop && engineWallpapers.some(w => motionOf(w) !== "") : allWallpapers.some(w => w.video || w.animated)

    // ── Choosing (see the top) ───────────────────────────────────────────
    // The entry being chosen, null the rest of the time.
    property var chosen: null
    readonly property bool choosing: chosen !== null
    // In the middle, waiting for its download.
    property bool awaiting: false
    // In the middle, waiting for its video to be drawn under it (a video
    // is set only once the card is there: a player starting up stalls the
    // shell for a moment, which would show as a jolt on the way).
    property bool settling: false
    // Its wallpaper is set (the card wears the "current" tag from then).
    property bool chosenSet: false
    // It was playing in the preview when it was chosen, so its picture is
    // that video.
    property bool chosenLive: false
    // The picker steps back (0..1) and the screen dims behind the card.
    property real hush: 0
    property real spot: 0
    // The card's size in the middle of the screen.
    readonly property real midScale: Math.max(1.4, Math.min(2.4, 0.5 * height / Math.max(1, cardH)))

    // ── Helpers ──────────────────────────────────────────────────────────
    // File name a Wallhaven result is saved under ("" for local entries).
    function savedName(entry) {
        return entry && entry.item ? Wallhaven.savePathFor(entry.item).split("/").pop() : "";
    }

    // A result from the internet (Wallhaven, the Workshop).
    function remote(entry) {
        return !!entry && (!!entry.item || !!entry.workshop);
    }

    // Where a remote entry comes from: its downloads' state is there.
    function fetcherOf(entry) {
        return entry && entry.workshop ? WorkshopWallpapers : Wallhaven;
    }

    function isSaved(entry) {
        if (!entry)
            return false;
        if (entry.workshop)
            return WorkshopWallpapers.isInstalled(entry.fileName);
        return !entry.item || localNames[savedName(entry)] === true;
    }

    // An entry's name as the wallpaper's: a file name, a Wallpaper Engine id.
    function nameOf(entry) {
        return entry.item ? savedName(entry) : entry.fileName;
    }

    function isEngine(entry) {
        return !!entry && (!!entry.engine || !!entry.workshop);
    }

    // A wallpaper subscribed to on Steam (installed): its id, or "".
    function subscriptionOf(entry) {
        if (!entry)
            return "";
        if (entry.workshop)
            return WorkshopWallpapers.isInstalled(entry.fileName) ? entry.fileName : "";
        return entry.engine ? WorkshopWallpapers.subscribedId(entry.engine.dir) : "";
    }

    // A wallpaper's Steam Workshop id (a Workshop result, or an installed
    // one subscribed from the Workshop), or "" (Wallpaper Engine's own
    // projects have no page).
    function workshopIdOf(entry) {
        if (!entry)
            return "";
        if (entry.workshop)
            return entry.fileName;
        if (!entry.engine)
            return "";
        const id = WorkshopWallpapers.subscribedId(entry.engine.dir);
        return id !== "" ? id : /^\d+$/.test(String(entry.engine.id ?? "")) ? String(entry.engine.id) : "";
    }

    // Copies the Workshop page of the wallpaper in front (C, or the link
    // button); the button says so for a moment.
    property string linkCopied: ""

    function copyLinkCurrent() {
        const id = workshopIdOf(currentEntry);
        if (!id)
            return;
        Quickshell.execDetached(["wl-copy", "https://steamcommunity.com/sharedfiles/filedetails/?id=" + id]);
        linkCopied = id;
        linkCopiedReset.restart();
    }

    Timer {
        id: linkCopiedReset
        interval: 1800
        onTriggered: window.linkCopied = ""
    }

    // Unsubscribing takes a second press (the button, or Delete): the
    // first arms it. Not the wallpaper on the desktop (its files go).
    property string unsubArmed: ""

    function unsubscribeCurrent() {
        const id = subscriptionOf(currentEntry);
        if (!id || WorkshopWallpapers.unsubscribingId !== "")
            return;
        if (unsubArmed === id && !isActive(currentEntry)) {
            unsubArmed = "";
            WorkshopWallpapers.unsubscribe(id);
        } else {
            unsubArmed = id;
            unsubDisarm.restart();
        }
    }

    Timer {
        id: unsubDisarm
        interval: 6000
        onTriggered: window.unsubArmed = ""
    }

    // Optimizes the video wallpaper in front for the screen, or (a second
    // press: the first arms it) goes back to its original video.
    property string originalArmed: ""

    function optimizeCurrent() {
        const e = currentEntry;
        const dir = e && e.engine && e.engine.type === "video" ? e.engine.dir : "";
        const p = dir ? WorkshopWallpapers.probes[dir] : null;
        if (!p || WorkshopWallpapers.optimizingDir !== "")
            return;
        if (p.optimized) {
            if (originalArmed === dir) {
                originalArmed = "";
                WorkshopWallpapers.unoptimize(dir);
            } else {
                originalArmed = dir;
                originalDisarm.restart();
            }
        } else if (p.video && p.target) {
            WorkshopWallpapers.optimize(dir);
        }
    }

    Timer {
        id: originalDisarm
        interval: 6000
        onTriggered: window.originalArmed = ""
    }

    function isActive(entry) {
        return !!entry && activeName === nameOf(entry) && activeEngine === isEngine(entry);
    }

    // A card's name.
    function titleOf(entry) {
        if (!entry)
            return "";
        if (entry.title)
            return entry.title;
        return entry.item ? "wallhaven " + entry.fileName : baseName(entry.fileName);
    }

    // "Scene", "Video", "Web".
    function engineKind(type) {
        return type ? type.charAt(0).toUpperCase() + type.substring(1) : "";
    }

    // The still a Wallpaper Engine card shows and its colours are read
    // from (the first time it's drawn, a full-size screenshot of it).
    function stillOf(entry) {
        return entry.engine.still || entry.engine.preview;
    }

    // What a card's colours are cached under.
    function swatchKey(entry) {
        return entry.engine ? stillOf(entry) : entry.fileName;
    }

    function baseName(name) {
        const dot = name.lastIndexOf(".");
        return dot > 0 ? name.substring(0, dot) : name;
    }

    function bytes(n) {
        return n >= 1048576 ? (n / 1048576).toFixed(1) + " MB" : Math.max(1, Math.round(n / 1024)) + " KB";
    }

    function compact(n) {
        return n >= 1000 ? (n / 1000).toFixed(n >= 10000 ? 0 : 1) + "k" : String(n);
    }

    // The line under a card's name.
    function metaOf(entry) {
        if (!entry)
            return "";
        if (entry.item)
            return entry.resolution + "  ·  ♥ " + compact(entry.favorites) + (entry.fileSize ? "  ·  " + bytes(entry.fileSize) : "");
        if (entry.workshop) {
            const w = entry.workshop;
            return [engineKind(w.type), w.resolution, "♥ " + compact(w.favorited), w.size ? bytes(w.size) : ""].filter(x => x).join("  ·  ");
        }
        if (entry.engine) {
            const w = entry.engine;
            const e = WallpaperSwatches.entry(stillOf(entry));
            // (A size only from a real still: previews are small squares.)
            return [engineKind(w.type), w.rating && w.rating !== "Everyone" ? w.rating : "", e && w.still !== w.preview && e.w > 0 ? e.w + " × " + e.h : ""].filter(x => x).join("  ·  ");
        }
        const parts = [];
        const dot = entry.fileName.lastIndexOf(".");
        if (dot > 0)
            parts.push(entry.fileName.substring(dot + 1).toUpperCase());
        const e = WallpaperSwatches.entry(entry.fileName);
        if (e && e.w > 0)
            parts.push(e.w + " × " + e.h);
        if (entry.size > 0)
            parts.push(bytes(entry.size));
        return parts.join("  ·  ");
    }

    // The colours a card stands for: its scheme, or Wallhaven's for it.
    function schemeOf(entry) {
        return entry && !remote(entry) ? WallpaperSwatches.scheme(swatchKey(entry)) : null;
    }

    // The picture a card and the preview show: a video's grabbed frame (once
    // the swatch worker has it), the file itself for anything else.
    function pictureOf(entry) {
        if (!entry)
            return "";
        if (entry.engine)
            return "file://" + stillOf(entry);
        if (!entry.video)
            return entry.fileUrl;
        const e = WallpaperSwatches.entry(entry.fileName);
        return e && e.f ? "file://" + e.f : "";
    }

    // Drawn squeezed to the screen rather than cut to cover it (a Wallpaper
    // Engine wallpaper, when linux-wallpaperengine stretches it): its blade,
    // card and preview are, too, so it keeps one shape from one to the next.
    function stretchedOf(entry) {
        return !!entry && !!entry.engine && WorkshopWallpapers.scaling === "stretch";
    }

    // What the live preview plays for a card: the file, when it moves.
    function motionOf(entry) {
        if (entry && entry.engine) {
            // A video wallpaper's video; a scene's animated preview, while
            // there's no full-size still of it (it's small).
            const w = entry.engine;
            if (w.type === "video" && w.file)
                return "file://" + w.dir + "/" + w.file;
            return /\.gif$/i.test(w.preview) && w.still === w.preview ? "file://" + w.preview : "";
        }
        return entry && !remote(entry) && (entry.video || entry.animated) ? entry.fileUrl : "";
    }

    function swatchOf(entry) {
        if (!entry)
            return "";
        if (entry.item)
            return entry.colors && entry.colors.length > 0 ? String(WallpaperSwatches.dressFrom(entry.colors).accent) : "";
        if (entry.workshop)
            return "";
        return WallpaperSwatches.swatch(swatchKey(entry));
    }

    // ── The list ─────────────────────────────────────────────────────────
    function rebuildList() {
        const arr = [];
        for (let i = 0; i < folderModel.count; i++) {
            arr.push({
                fileName: folderModel.get(i, "fileName"),
                fileUrl: String(folderModel.get(i, "fileUrl")),
                modified: folderModel.get(i, "fileModified"),
                size: folderModel.get(i, "fileSize"),
                video: WallpaperEngine.kind(folderModel.get(i, "fileName")) === "video",
                animated: WallpaperEngine.kind(folderModel.get(i, "fileName")) === "animated"
            });
        }
        allWallpapers = arr;
        resort();
        // Colours for the cards near the wallpaper on screen first.
        const at = Math.max(0, arr.findIndex(w => w.fileName === activeName));
        WallpaperSwatches.ensure(arr.map((w, i) => ({ w, d: Math.abs(i - at) })).sort((a, b) => a.d - b.d).map(x => x.w));
    }

    function resort() {
        const list = allWallpapers.map((w, i) => ({ w, i }));
        if (sort === "newest") {
            list.sort((a, b) => (b.w.modified - a.w.modified) || (a.i - b.i));
        } else if (sort === "colour") {
            const key = {};
            for (const x of list)
                key[x.w.fileName] = WallpaperSwatches.hueKey(x.w.fileName);
            list.sort((a, b) => (key[a.w.fileName] - key[b.w.fileName]) || (a.i - b.i));
        }
        sortedWallpapers = list.map(x => x.w);
    }

    function setSort(s) {
        if (s === sort)
            return;
        WallpaperSwatches.sort = s;
        reshuffle(resort);
    }

    // The other look: the one shown is put away, and the new one dealt.
    function setDesign(d) {
        if (d === design || choosing)
            return;
        reshuffle(() => SettingsConfig.wallpaperPickerDesign = d);
    }

    function setMode(m) {
        if (m === mode)
            return;
        reshuffle(() => {
            modeChanging = true;
            mode = m;
            if (m === "wallhaven" && Wallhaven.onlineWallpapers.length === 0 && !Wallhaven.isFetchingOnline)
                Wallhaven.fetchWallhaven(true);
            if (m === "engine")
                enterEngine();
            Qt.callLater(refocus);
        });
    }

    // Wallpaper Engine: what's installed is listed again (Steam may have
    // downloaded more), the Workshop's first page fetched.
    function enterEngine() {
        WorkshopWallpapers.refresh();
        if (workshop && WorkshopWallpapers.results.length === 0 && !WorkshopWallpapers.fetching)
            WorkshopWallpapers.fetch(true);
    }

    function setEngineSource(src) {
        if (src === engineSource && engine)
            return;
        reshuffle(() => {
            modeChanging = true;
            engineSource = src;
            mode = "engine";
            enterEngine();
            Qt.callLater(refocus);
        });
    }

    // Colours for the installed Wallpaper Engine cards, read from their
    // stills like any wallpaper's.
    function readEngineColours() {
        WallpaperSwatches.ensure(engineWallpapers.map(w => ({ fileName: stillOf(w), modified: null })), "engine");
    }

    // After the list changes: a new source (or a first list) starts on the
    // wallpaper on screen, or its first card; otherwise the card in front
    // stays in front wherever it went (or, gone, its place does).
    function refocus() {
        const list = displayedWallpapers;
        let i = -1;
        if (modeChanging || frontName === "") {
            modeChanging = false;
            i = online ? -1 : list.findIndex(w => w.fileName === activeName);
        } else {
            i = list.findIndex(w => w.fileName === frontName);
            if (i < 0)
                i = Math.min(currentIndex, list.length - 1);
        }
        if (i < 0)
            i = list.length > 0 ? 0 : -1;
        if (i !== currentIndex || Math.abs(pos - Math.max(0, i)) > 0.001)
            place(i);
        frontName = i >= 0 ? list[i].fileName : "";
    }

    // ── Moving through the deck ──────────────────────────────────────────
    // Straight to a card, no travel.
    function place(i) {
        posAnim.stop();
        currentIndex = i;
        pos = Math.max(0, i);
    }

    // To a card, the deck turning; a long way is cut short.
    function go(i) {
        if (count === 0 || choosing)
            return;
        i = Math.max(0, Math.min(count - 1, i));
        currentIndex = i;
        posAnim.stop();
        if (Math.abs(i - pos) > side + 2)
            pos = i - Math.sign(i - pos) * 3;
        posAnim.to = i;
        posAnim.start();
    }

    function step(d) {
        go(currentIndex < 0 ? 0 : currentIndex + d);
    }

    function random() {
        if (count > 1)
            go((currentIndex + 1 + Math.floor(Math.random() * (count - 1))) % count);
    }

    // A new source or order: the hand is put away, `change` made out of
    // sight, and the new hand dealt.
    function reshuffle(change) {
        if (shuffleAnim.running && shuffleAnim.change) {
            const pending = shuffleAnim.change;
            shuffleAnim.change = null;
            pending();
        }
        if (!visible || closing || openAnim.running || choosing) {
            change();
            return;
        }
        shuffleAnim.change = change;
        shuffleAnim.restart();
    }

    // ── Acting on the card in front ──────────────────────────────────────
    // Sets it, and the card is chosen (see the top), or the picker goes
    // first for the transition, or it's just set and the picker stays
    // open. A Wallhaven result is downloaded first (once; a saved one is
    // set from disk).
    function pickCurrent() {
        const e = currentEntry;
        if (!e || isActive(e) || choosing || closing)
            return;
        const downloading = fetcherOf(e).downloadingWallpaperId;
        // Another one is downloading.
        if (remote(e) && !isSaved(e) && downloading !== "" && downloading !== e.fileName)
            return;
        if (choiceStyle === "transition") {
            leaveAndSet(e, downloading);
            return;
        }
        // Chosen first: the wallpaper under it then changes without its
        // transition (see WallpaperEngine.pickerCovers). A video waits till
        // the card's in the middle (arrived()).
        const animate = choiceStyle === "grow";
        if (animate)
            choose(e);
        if (e.engine) {
            WallpaperEngine.set(e.engine.dir);
        } else if (e.workshop) {
            // Installed already, or subscribed to and set once Steam has
            // downloaded it.
            if (isSaved(e)) {
                WallpaperEngine.set(WorkshopWallpapers.byId[e.fileName].dir);
            } else if (downloading === "") {
                lastDownload = e.fileName;
                WorkshopWallpapers.subscribeAndSet(e.workshop);
            }
        } else if (!e.item) {
            if (!animate || !e.video)
                WallpaperEngine.set(e.fileUrl);
        } else if (isSaved(e)) {
            WallpaperEngine.set(Wallhaven.savePathFor(e.item));
        } else if (downloading === "") {
            lastDownload = e.fileName;
            Wallhaven.downloadAndSetWallpaper(e.item);
        }
    }

    // "transition": the picker goes first, and the wallpaper is set the
    // moment it's gone (closeAnim), so its transition plays in plain view.
    // One still to download is fetched first, the picker staying open with
    // its progress till it's in (leaveDone()).
    function leaveAndSet(e, downloading) {
        let path = "";
        if (e.engine) {
            path = e.engine.dir;
        } else if (e.workshop && isSaved(e)) {
            path = WorkshopWallpapers.byId[e.fileName].dir;
        } else if (!e.item && !e.workshop) {
            path = e.fileUrl;
        } else if (e.item && isSaved(e)) {
            path = Wallhaven.savePathFor(e.item);
        } else {
            // Not here yet: downloaded (not set: that's done as the picker
            // goes), and waited for.
            if (downloading === "") {
                lastDownload = e.fileName;
                if (e.workshop)
                    WorkshopWallpapers.subscribeAndSet(e.workshop, false);
                else
                    Wallhaven.downloadAndSetWallpaper(e.item, false);
            }
            leaving = e;
            return;
        }
        leave(path);
    }

    // A download the picker waited for is over: set it as the picker
    // goes, or (it failed) stay, the failure showing.
    function leaveDone() {
        const e = leaving;
        leaving = null;
        // (A Wallhaven file is checked by the error alone: the folder's
        // list may not have caught up with it yet.)
        if (!e || closing || fetcherOf(e).downloadError !== "" || (e.workshop && !WorkshopWallpapers.byId[e.fileName]))
            return;
        if (isSet(e))
            leave("");
        else
            leave(e.workshop ? WorkshopWallpapers.byId[e.fileName].dir : Wallhaven.savePathFor(e.item));
    }

    // The picker goes, and `path` is set as it does.
    function leave(path) {
        pendingSet = path;
        // A video playing in the preview is let go now, while the picker
        // fades, rather than as it's destroyed in the middle of the
        // transition (unloading a player stalls the shell for a moment).
        motionTimer.stop();
        backdrop.motion = "";
        backdrop.playing = "";
        if (settingsOpen)
            setSettingsOpen(false);
        close();
    }

    // Sets what leaveAndSet() left to set (as the picker goes, or if it's
    // opened again before it has).
    function flushPending() {
        if (pendingSet === "")
            return;
        const p = pendingSet;
        pendingSet = "";
        WallpaperEngine.set(p);
    }

    // On to the chosen one's last move (the fan's, or the deck's).
    function startBloom() {
        if (fan)
            fanBloomAnim.restart();
        else if (carousel)
            ringBloomAnim.restart();
        else
            bloomAnim.restart();
    }

    // The wallpaper on screen is this entry's (read from the engine, not
    // activeName, which may lag inside the engine's change handlers).
    function isSet(entry) {
        const name = WallpaperEngine.current.split("/").pop();
        return !!entry && name === nameOf(entry) && (WallpaperEngine.kind(WallpaperEngine.current) === "engine") === isEngine(entry);
    }

    // The slot holding an entry, if it's in the hand.
    function slotOf(entry) {
        for (let i = 0; i < hand.count; i++) {
            const s = hand.itemAt(i);
            if (s && s.live && s.entry && s.entry.fileName === entry.fileName)
                return s;
        }
        return null;
    }

    // The card in front's place, the hand dealt.
    function frontPlace() {
        return {
            x: pivotX - cardW / 2,
            y: pivotY - handR - lift - cardH / 2 + peek * (cardH * 1.25 + 120 * u),
            rotation: 0,
            scale: frontScale
        };
    }

    // The card goes from the hand to the middle of the screen.
    function choose(e) {
        posAnim.stop();
        if (shuffleAnim.running) {
            const change = shuffleAnim.change;
            shuffleAnim.change = null;
            shuffleAnim.stop();
            if (change)
                change();
        }
        openAnim.stop();
        backdropTimer.stop();
        hiresTimer.stop();
        motionTimer.stop();
        if (fan || carousel) {
            // The blades (cards) open again for it.
            peekKept = false;
            peekHeld = false;
        }
        const from = slotOf(e) ?? frontPlace();
        flight.x = from.x;
        flight.y = from.y;
        flight.rotation = from.rotation;
        flight.scale = from.scale;
        flight.glow = 0;
        flight.ring = 0;
        flight.pulse = 0;
        flight.shine = -1;
        flight.fade = 0;
        flight.bloom = 0;
        chosenLive = backdrop.playing !== "" && backdrop.playing === motionOf(e) && backdrop.motionShown > 0.99;
        // Nothing new starts playing behind it (and nothing's unloaded
        // while it moves: that's left to the picker's end).
        if (!chosenLive)
            backdrop.motionPaused = true;
        // The preview shows it (a double-click picks before it has).
        const picture = e.fullUrl || pictureOf(e);
        if (picture)
            backdrop.show(picture, !!e.fullUrl);
        // Keys to the picker, not a field left focused.
        if (settingsOpen)
            setSettingsOpen(false);
        else
            keys.forceActiveFocus();
        chosenSet = false;
        awaiting = false;
        settling = false;
        chosen = e;
        if (fan)
            fanRiseAnim.restart();
        else if (carousel)
            ringRiseAnim.restart();
        else
            riseAnim.restart();
    }

    // In the middle: on to the wallpaper, or wait for the download, or
    // set a video and wait for it to be drawn.
    function arrived() {
        if (!chosen.item && chosen.video && !isSet(chosen)) {
            settling = true;
            settleTimer.start();
            WallpaperEngine.set(chosen.fileUrl);
            if (WallpaperEngine.external)
                settled();
        } else if (isSet(chosen)) {
            startBloom();
        } else {
            awaiting = true;
        }
    }

    function settled() {
        if (!settling)
            return;
        settling = false;
        settleTimer.stop();
        startBloom();
    }

    // The picture fills the screen: the picker goes once the wallpaper
    // itself is drawn under it (another program's, it can't tell: at once).
    function bloomed() {
        spot = 0;
        if (WallpaperEngine.external || WallpaperEngine.drawn === WallpaperEngine.current)
            close();
        else
            revealTimer.start();
    }

    // Back into the hand (its download failed, or Esc while it waited).
    function returnCard() {
        if (!choosing || backAnim.running || fanBackAnim.running || ringBackAnim.running)
            return;
        // Steam carries on downloading it; it's just not set when done.
        if (chosen.workshop)
            WorkshopWallpapers.cancelDownload();
        riseAnim.stop();
        bloomAnim.stop();
        awaiting = false;
        settling = false;
        place(currentIndex);
        if (fan) {
            fanRiseAnim.stop();
            fanBloomAnim.stop();
            fanBackAnim.restart();
            return;
        }
        if (carousel) {
            ringRiseAnim.stop();
            ringBloomAnim.stop();
            ringBackAnim.restart();
            return;
        }
        const to = frontPlace();
        backAnim.toX = to.x;
        backAnim.toY = to.y;
        backAnim.toScale = to.scale;
        backAnim.restart();
    }

    function resetChoice() {
        riseAnim.stop();
        bloomAnim.stop();
        backAnim.stop();
        fanRiseAnim.stop();
        fanBloomAnim.stop();
        fanBackAnim.stop();
        fanOpen = 0;
        ringRiseAnim.stop();
        ringBloomAnim.stop();
        ringBackAnim.stop();
        ringOpen = 0;
        revealTimer.stop();
        chosen = null;
        awaiting = false;
        settling = false;
        settleTimer.stop();
        chosenSet = false;
        chosenLive = false;
        hush = 0;
        spot = 0;
        flight.bloom = 0;
    }

    function toggleFavorite(name) {
        if (name && localFiles)
            WallpaperFavorites.toggle(name);
    }

    function togglePeek() {
        peekKept = !peekKept;
    }

    function setSettingsOpen(on) {
        settingsOpen = on;
        if (on)
            settingsCard.reset();
        else
            keys.forceActiveFocus();
    }

    // ── Opening and closing ──────────────────────────────────────────────
    function open() {
        if (visible) {
            // Reopened while the close animation plays (what was picked
            // for the transition is set now).
            closeAnim.stop();
            flushPending();
            if (choosing) {
                resetChoice();
                place(currentIndex);
            }
            openAnim.restart();
        } else {
            visible = true;
        }
    }

    function close() {
        // A download waited for is still fetched, but not set.
        leaving = null;
        openAnim.stop();
        closeAnim.restart();
    }

    anchors.fill: parent
    visible: false
    focus: true

    // Being destroyed (resetSearch() then empties the Wallhaven list).
    property bool dying: false

    Component.onDestruction: {
        dying = true;
        flushPending();
        Wallhaven.resetSearch();
        WorkshopWallpapers.resetSearch();
        if (WallpaperEngine.pickerCovers === Screen.name)
            WallpaperEngine.pickerCovers = "";
    }

    onVisibleChanged: {
        if (!visible)
            return;
        resetChoice();
        // A Workshop failure from an earlier opening (Steam not running
        // then) isn't news now.
        WorkshopWallpapers.clearErrors();
        peekKept = false;
        peekHeld = false;
        settingsOpen = false;
        place(displayedWallpapers.findIndex(w => w.fileName === activeName));
        if (currentIndex < 0 && count > 0)
            place(0);
        backdrop.show(currentEntry ? (currentEntry.fullUrl || pictureOf(currentEntry)) : "", true);
        backdrop.motion = "";
        backdrop.motionPaused = false;
        motionTimer.restart();
        keys.forceActiveFocus();
        closeAnim.stop();
        openAnim.restart();
    }
    // The card in front is whatever the deck moves to, never what a new
    // list happens to put at its index (read from the list: currentEntry
    // may not have caught up yet).
    onCurrentIndexChanged: {
        const e = displayedWallpapers[currentIndex];
        frontName = e ? e.fileName : "";
    }
    onDisplayedWallpapersChanged: {
        if (!dying)
            Qt.callLater(refocus);
    }
    onEngineWallpapersChanged: {
        if (engine && !dying)
            readEngineColours();
    }
    onEngineChanged: {
        if (engine)
            readEngineColours();
    }
    onLiveChanged: {
        if (choosing)
            return;
        backdrop.motion = live ? motionOf(currentEntry) : "";
        backdrop.motionPaused = false;
    }
    onChoosingChanged: {
        if (choosing)
            WallpaperEngine.pickerCovers = Screen.name;
        else if (WallpaperEngine.pickerCovers === Screen.name)
            WallpaperEngine.pickerCovers = "";
    }
    onCurrentEntryChanged: {
        unsubArmed = "";
        // The failure note belongs to the card it happened on.
        if (!currentEntry || currentEntry.fileName !== lastDownload)
            WorkshopWallpapers.clearErrors();
        // A chosen card keeps the preview as it is.
        if (choosing)
            return;
        // The picture behind waits for the deck to slow down, and the
        // live preview for it to stop (the one playing pauses and fades
        // meanwhile, unless it's this card's).
        backdropTimer.restart();
        backdrop.motionPaused = backdrop.playing !== motionOf(currentEntry);
        motionTimer.restart();
        // The next page of results as the end comes into view.
        if (wallhaven && currentIndex >= count - 8)
            Wallhaven.fetchNextPage();
        if (workshop && currentIndex >= count - 8)
            WorkshopWallpapers.fetchNext();
        // Colours for the cards in hand first.
        if (!online && WallpaperSwatches.scanning) {
            const names = [];
            for (let d = 0; d <= side; d++) {
                for (const i of d === 0 ? [currentIndex] : [currentIndex - d, currentIndex + d]) {
                    const e = displayedWallpapers[i];
                    if (e && !WallpaperSwatches.entry(swatchKey(e)))
                        names.push(swatchKey(e));
                }
            }
            WallpaperSwatches.prioritize(names);
        }
    }

    Connections {
        target: WallpaperEngine

        // A chosen Wallhaven result, downloaded and set.
        function onCurrentChanged() {
            if (window.awaiting && window.isSet(window.chosen)) {
                window.awaiting = false;
                window.startBloom();
            }
        }

        // The wallpaper drawn under a chosen card: on with it (a video's,
        // set as the card arrived), or time to go (once it has grown into
        // the picture).
        function onDrawnChanged() {
            if (WallpaperEngine.drawn !== WallpaperEngine.current)
                return;
            if (window.settling) {
                window.settled();
            } else if (revealTimer.running) {
                revealTimer.stop();
                window.close();
            }
        }
    }

    Connections {
        target: Wallhaven

        // A chosen Wallhaven result whose download failed goes back; one
        // waited for ("transition") is set as the picker goes.
        function onDownloadingWallpaperIdChanged() {
            if (window.choosing && window.chosen.item && Wallhaven.downloadingWallpaperId === "" && Wallhaven.downloadError !== "")
                window.returnCard();
            if (window.leaving && window.leaving.item && Wallhaven.downloadingWallpaperId === "")
                window.leaveDone();
        }
    }

    Connections {
        target: WorkshopWallpapers

        // So does a Workshop one Steam couldn't get (and one waited for
        // is set as the picker goes).
        function onDownloadingWallpaperIdChanged() {
            if (window.choosing && window.chosen.workshop && WorkshopWallpapers.downloadingWallpaperId === "" && WorkshopWallpapers.downloadError !== "")
                window.returnCard();
            if (window.leaving && window.leaving.workshop && WorkshopWallpapers.downloadingWallpaperId === "")
                window.leaveDone();
        }
    }

    Connections {
        target: WallpaperSwatches

        // A video's frame, once it's grabbed.
        function onRevisionChanged() {
            if (!window.choosing && window.currentEntry && window.currentEntry.video && backdrop.wanted !== window.pictureOf(window.currentEntry))
                backdropTimer.restart();
        }

        // The colour sort, once every colour is in.
        function onScanFinished() {
            if (window.sort === "colour")
                window.reshuffle(window.resort);
        }
    }

    // The deck turning.
    NumberAnimation {
        id: posAnim
        target: window
        property: "pos"
        duration: 380
        easing.type: Easing.OutCubic
    }

    SequentialAnimation {
        id: shuffleAnim

        property var change: null

        NumberAnimation { target: window; property: "deal"; to: 0.1; duration: 170; easing.type: Easing.InQuad }
        ScriptAction {
            script: {
                const c = shuffleAnim.change;
                shuffleAnim.change = null;
                if (c)
                    c();
            }
        }
        NumberAnimation { target: window; property: "deal"; to: 1; duration: 560; easing.type: Easing.OutCubic }
    }

    ParallelAnimation {
        id: openAnim
        NumberAnimation { target: window; property: "shown"; to: 1; duration: 380; easing.type: Easing.OutCubic }
        NumberAnimation { target: window; property: "deal"; to: 1; duration: 760; easing.type: Easing.OutCubic }
    }

    ParallelAnimation {
        id: closeAnim
        NumberAnimation { target: window; property: "shown"; to: 0; duration: window.choosing ? 340 : 240; easing.type: Easing.InCubic }
        NumberAnimation { target: window; property: "deal"; to: 0; duration: 220; easing.type: Easing.InCubic }
        onFinished: {
            window.visible = false;
            window.flushPending();
        }
    }

    // ── Choosing, in three moves ─────────────────────────────────────────
    // 1. Slowly out of the hand to the middle of the screen, upright and
    // larger, while the rest of the hand is put away and the picker
    // steps back.
    ParallelAnimation {
        id: riseAnim
        // (Picked as the picker opened: it finishes opening.)
        NumberAnimation { target: window; property: "shown"; to: 1; duration: 300; easing.type: Easing.OutCubic }
        NumberAnimation { target: window; property: "deal"; to: 0; duration: 560; easing.type: Easing.InCubic }
        NumberAnimation { target: window; property: "hush"; to: 1; duration: 420; easing.type: Easing.OutCubic }
        NumberAnimation { target: window; property: "spot"; to: 1; duration: 1000; easing.type: Easing.InOutQuad }
        NumberAnimation { target: flight; property: "x"; to: window.width / 2 - window.cardW / 2; duration: 1250; easing.type: Easing.InOutCubic }
        NumberAnimation { target: flight; property: "y"; to: window.height / 2 - window.cardH / 2; duration: 1250; easing.type: Easing.InOutCubic }
        NumberAnimation { target: flight; property: "rotation"; to: 0; duration: 900; easing.type: Easing.OutCubic }
        NumberAnimation { target: flight; property: "scale"; to: window.midScale; duration: 1250; easing.type: Easing.InOutCubic }
        NumberAnimation { target: flight; property: "glow"; to: 1; duration: 1250; easing.type: Easing.InQuad }
        onFinished: window.arrived()
    }

    // 2. Chosen: the tag pops, a ring goes out and light crosses the
    // picture; 3. the picture grows into the wallpaper.
    SequentialAnimation {
        id: bloomAnim
        ScriptAction {
            script: {
                window.chosenSet = true;
                chosenCard.popTag();
            }
        }
        ParallelAnimation {
            NumberAnimation { target: flight; property: "ring"; from: 0; to: 1; duration: 800; easing.type: Easing.OutCubic }
            NumberAnimation { target: flight; property: "shine"; from: -0.35; to: 1.35; duration: 820; easing.type: Easing.InOutSine }
            SequentialAnimation {
                NumberAnimation { target: flight; property: "pulse"; to: 1; duration: 170; easing.type: Easing.OutCubic }
                NumberAnimation { target: flight; property: "pulse"; to: 0; duration: 480; easing.type: Easing.InOutQuad }
            }
        }
        PauseAnimation { duration: 100 }
        // The card falls away from round its picture, which grows.
        ParallelAnimation {
            NumberAnimation { target: flight; property: "fade"; to: 1; duration: 320; easing.type: Easing.OutQuad }
            NumberAnimation { target: flight; property: "glow"; to: 0; duration: 380; easing.type: Easing.OutQuad }
            NumberAnimation { target: flight; property: "bloom"; to: 1; duration: 1000; easing.type: Easing.InOutCubic }
        }
        ScriptAction { script: window.bloomed() }
    }

    // Back into the hand.
    ParallelAnimation {
        id: backAnim

        property real toX: 0
        property real toY: 0
        property real toScale: 1

        NumberAnimation { target: window; property: "deal"; to: 1; duration: 620; easing.type: Easing.OutCubic }
        NumberAnimation { target: window; property: "hush"; to: 0; duration: 420; easing.type: Easing.OutCubic }
        NumberAnimation { target: window; property: "spot"; to: 0; duration: 420; easing.type: Easing.OutCubic }
        NumberAnimation { target: flight; property: "x"; to: backAnim.toX; duration: 620; easing.type: Easing.InOutCubic }
        NumberAnimation { target: flight; property: "y"; to: backAnim.toY; duration: 620; easing.type: Easing.InOutCubic }
        NumberAnimation { target: flight; property: "rotation"; to: 0; duration: 620; easing.type: Easing.OutCubic }
        NumberAnimation { target: flight; property: "scale"; to: backAnim.toScale; duration: 620; easing.type: Easing.InOutCubic }
        NumberAnimation { target: flight; property: "glow"; to: 0; duration: 300 }
        onFinished: {
            window.chosen = null;
            window.chosenLive = false;
            motionTimer.restart();
        }
    }

    // ── Choosing in the fan ──────────────────────────────────────────────
    // 1. The blade in front opens a little and the picker steps back;
    // 2. it opens over the whole screen (the rest squeezed out to the hub
    // and fading), the preview under it being its picture.
    ParallelAnimation {
        id: fanRiseAnim
        NumberAnimation { target: window; property: "shown"; to: 1; duration: 300; easing.type: Easing.OutCubic }
        NumberAnimation { target: window; property: "deal"; to: 1; duration: 420; easing.type: Easing.OutCubic }
        NumberAnimation { target: window; property: "hush"; to: 1; duration: 420; easing.type: Easing.OutCubic }
        NumberAnimation { target: window; property: "fanOpen"; to: 0.16; duration: 620; easing.type: Easing.OutCubic }
        onFinished: window.arrived()
    }

    SequentialAnimation {
        id: fanBloomAnim
        ScriptAction { script: window.chosenSet = true }
        NumberAnimation { target: window; property: "fanOpen"; to: 1; duration: 950; easing.type: Easing.InOutCubic }
        ScriptAction { script: window.bloomed() }
    }

    // Back into the fan.
    ParallelAnimation {
        id: fanBackAnim
        NumberAnimation { target: window; property: "fanOpen"; to: 0; duration: 520; easing.type: Easing.OutCubic }
        NumberAnimation { target: window; property: "hush"; to: 0; duration: 420; easing.type: Easing.OutCubic }
        onFinished: {
            window.chosen = null;
            window.chosenLive = false;
            motionTimer.restart();
        }
    }

    // ── Choosing in the carousel ─────────────────────────────────────────
    // 1. The ring comes round to the card (a double-click may have started
    // it turning), which grows a little as the picker steps back;
    // 2. it opens over the whole screen, the rest of the ring fading.
    ParallelAnimation {
        id: ringRiseAnim
        NumberAnimation { target: window; property: "shown"; to: 1; duration: 300; easing.type: Easing.OutCubic }
        NumberAnimation { target: window; property: "deal"; to: 1; duration: 420; easing.type: Easing.OutCubic }
        NumberAnimation { target: window; property: "hush"; to: 1; duration: 420; easing.type: Easing.OutCubic }
        NumberAnimation { target: window; property: "pos"; to: window.currentIndex; duration: 380; easing.type: Easing.OutCubic }
        NumberAnimation { target: window; property: "ringOpen"; to: 0.1; duration: 620; easing.type: Easing.OutCubic }
        onFinished: window.arrived()
    }

    SequentialAnimation {
        id: ringBloomAnim
        ScriptAction { script: window.chosenSet = true }
        NumberAnimation { target: window; property: "ringOpen"; to: 1; duration: 950; easing.type: Easing.InOutCubic }
        ScriptAction { script: window.bloomed() }
    }

    // Back into the ring.
    ParallelAnimation {
        id: ringBackAnim
        NumberAnimation { target: window; property: "ringOpen"; to: 0; duration: 520; easing.type: Easing.OutCubic }
        NumberAnimation { target: window; property: "hush"; to: 0; duration: 420; easing.type: Easing.OutCubic }
        onFinished: {
            window.chosen = null;
            window.chosenLive = false;
            motionTimer.restart();
        }
    }

    // Waiting on the wallpaper to be drawn under the picture, not forever.
    Timer {
        id: revealTimer
        interval: 2500
        onTriggered: window.close()
    }

    // Nor on a video starting up under the card in the middle.
    Timer {
        id: settleTimer
        interval: 3000
        onTriggered: window.settled()
    }

    // Full resolution once the selection settles; a local picture as soon
    // as browsing slows down.
    Timer {
        id: backdropTimer
        interval: 110
        onTriggered: {
            const e = window.currentEntry;
            if (window.choosing)
                return;
            if (!e) {
                backdrop.show("");
            } else if (e.fullUrl) {
                backdrop.show(e.fileUrl);
                hiresTimer.restart();
            } else {
                backdrop.show(window.pictureOf(e));
            }
        }
    }

    Timer {
        id: hiresTimer
        interval: 550
        onTriggered: {
            if (!window.choosing && window.currentEntry && window.currentEntry.fullUrl)
                backdrop.show(window.currentEntry.fullUrl, true);
        }
    }

    // The live preview changes only once the deck has been still for a
    // moment, the picture behind it faded in (a player loading or
    // unloading stalls the shell briefly: not mid-motion, and not for
    // every card passed on the way).
    Timer {
        id: motionTimer
        interval: 700
        onTriggered: {
            if (window.choosing)
                return;
            backdrop.motion = window.live ? window.motionOf(window.currentEntry) : "";
            backdrop.motionPaused = false;
        }
    }

    FolderListModel {
        id: folderModel
        folder: window.srcDir
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.gif", "*.mp4", "*.webm", "*.mkv", "*.mov", "*.m4v"]
        caseSensitive: false
        showDirs: false
        sortField: FolderListModel.Name
        onCountChanged: window.rebuildList()
    }

    // Measures a card (the deck's geometry needs its height).
    SwatchCard {
        id: gauge
        visible: false
        u: window.u
        title: "Wallpaper"
        meta: "JPG"
    }

    // ── The try-on: the picker wears the front card's colours ───────────
    Item {
        id: tint

        readonly property var dress: {
            const e = window.currentEntry;
            const s = window.schemeOf(e);
            if (s)
                return WallpaperSwatches.dressOf(s);
            if (e && e.item && e.colors && e.colors.length > 0)
                return WallpaperSwatches.dressFrom(e.colors);
            return null;
        }

        property color accent: dress ? dress.accent : Colors.primary
        property color accentInk: dress ? dress.accentInk : Colors.on_primary
        property color surface: dress ? dress.low : Colors.surface_container_low
        property color raised: dress ? dress.raised : Colors.surface_container_high
        property color ink: dress ? dress.ink : Colors.on_surface
        property color muted: dress ? dress.muted : Colors.on_surface_variant
        property color line: dress ? dress.line : Colors.outline_variant

        visible: false

        Behavior on accent { ColorAnimation { duration: 420; easing.type: Easing.OutCubic } }
        Behavior on accentInk { ColorAnimation { duration: 420; easing.type: Easing.OutCubic } }
        Behavior on surface { ColorAnimation { duration: 420; easing.type: Easing.OutCubic } }
        Behavior on raised { ColorAnimation { duration: 420; easing.type: Easing.OutCubic } }
        Behavior on ink { ColorAnimation { duration: 420; easing.type: Easing.OutCubic } }
        Behavior on muted { ColorAnimation { duration: 420; easing.type: Easing.OutCubic } }
        Behavior on line { ColorAnimation { duration: 420; easing.type: Easing.OutCubic } }
    }

    // ── The picture ──────────────────────────────────────────────────────
    // The desktop dimmed, until the picture is in.
    Rectangle {
        anchors.fill: parent
        color: Colors.scrim
        opacity: 0.55 * window.shown * (1 - window.hush)
    }

    WallpaperBackdrop {
        id: backdrop
        anchors.fill: parent
        opacity: window.shown
        stretched: window.stretchedOf(window.currentEntry)
    }

    // A Workshop result with nothing sharper than its preview (a square of
    // 192–1024 px, a blur stretched over the screen), or an installed one
    // with no still but that (a 3D scene): the preview at its own size
    // (half again at most, for the small GIFs) in the room above the deck,
    // over a blur of itself.
    Item {
        id: framedPreview

        readonly property var entry: window.currentEntry
        readonly property string picture: !entry ? ""
            : entry.workshop ? (entry.fullUrl ? "" : entry.fileUrl)
            : entry.engine && entry.engine.preview && entry.engine.still === entry.engine.preview ? "file://" + entry.engine.preview : ""
        readonly property bool wanted: picture !== "" && !window.choosing
        readonly property real roomTop: window.notesY + 8 * window.u
        readonly property real roomBottom: window.fan ? window.height - 190 * window.u
            : window.carousel ? window.ringCY - window.ringCardH / 2 - 24 * window.u + window.peek * window.height * 0.4
            : window.frontTop - 28 * window.u + window.peek * (window.cardH * 1.25 + 120 * window.u)
        readonly property real nativeW: Math.max(1, framedPicture.implicitWidth)
        readonly property real nativeH: Math.max(1, framedPicture.implicitHeight)
        readonly property real fit: Math.min((width - 160 * window.u) / nativeW, Math.max(80 * window.u, roomBottom - roomTop) / nativeH, nativeW < 512 ? 1.5 : 1)

        anchors.fill: parent
        opacity: (wanted && framedPicture.status === Image.Ready ? 1 : 0) * window.shown
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }

        // The preview behind, blurred out of its smear.
        MultiEffect {
            anchors.fill: parent
            source: backdrop
            blurEnabled: true
            blur: 1
            blurMax: 64
            brightness: -0.2
            saturation: 0.15
        }

        RectangularShadow {
            anchors.fill: framedPicture
            offset.y: 14 * window.u
            blur: 36 * window.u
            radius: DesktopTheme.rad(12) * window.u
            color: Qt.rgba(0, 0, 0, 0.5)
        }

        AnimatedImage {
            id: framedPicture
            x: Math.round((parent.width - width) / 2)
            y: Math.round(framedPreview.roomTop + Math.max(0, (framedPreview.roomBottom - framedPreview.roomTop - height) / 2))
            width: Math.round(framedPreview.nativeW * framedPreview.fit)
            height: Math.round(framedPreview.nativeH * framedPreview.fit)
            source: framedPreview.wanted ? framedPreview.picture : ""
            asynchronous: true
            cache: false
            smooth: true
            mipmap: true
            playing: framedPreview.visible
        }

        Rectangle {
            anchors.fill: framedPicture
            anchors.margins: -1
            color: "transparent"
            radius: DesktopTheme.rad(4) * window.u
            border.width: 1
            border.color: Colors.withAlpha(Colors.on_surface, 0.18)
        }
    }

    // Shade at the head and the foot, so the header and the deck read on
    // any picture; it lifts while peeking.
    Rectangle {
        anchors.fill: parent
        visible: !window.fan
        opacity: window.shown * (1 - 0.85 * window.peek) * (1 - window.hush)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.66) }
            GradientStop { position: 0.13; color: Qt.rgba(0, 0, 0, 0.32) }
            GradientStop { position: 0.24; color: Qt.rgba(0, 0, 0, 0.06) }
            GradientStop { position: 0.5; color: Qt.rgba(0, 0, 0, 0) }
            GradientStop { position: 0.78; color: Qt.rgba(0, 0, 0, 0.18) }
            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.6) }
        }
    }

    // Dimmed behind a chosen card.
    Rectangle {
        anchors.fill: parent
        color: "black"
        visible: opacity > 0
        opacity: 0.55 * window.spot * window.shown
    }

    // The wheel browses wherever it turns; a click on the picture peeks.
    MouseArea {
        property real acc: 0

        anchors.fill: parent
        onClicked: window.togglePeek()
        onWheel: wheel => {
            const d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : -wheel.angleDelta.x;
            if (Math.sign(d) !== Math.sign(acc))
                acc = 0;
            acc += d;
            while (acc >= 120) {
                window.step(-1);
                acc -= 120;
            }
            while (acc <= -120) {
                window.step(1);
                acc += 120;
            }
            wheelReset.restart();
        }

        Timer {
            id: wheelReset
            interval: 400
            onTriggered: parent.acc = 0
        }
    }

    // ── Keys ─────────────────────────────────────────────────────────────
    Item {
        id: keys
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            const k = event.key;
            // While a card is chosen: Esc sends a waiting one back, or
            // skips to the end.
            if (window.choosing) {
                if (k === Qt.Key_Escape && !event.isAutoRepeat) {
                    if (window.awaiting)
                        window.returnCard();
                    else if (!backAnim.running && !fanBackAnim.running && !ringBackAnim.running)
                        window.close();
                }
                event.accepted = true;
                return;
            }
            if (k === Qt.Key_Escape) {
                if (window.leaving)
                    window.leaving = null;
                else if (window.settingsOpen)
                    window.setSettingsOpen(false);
                else if (window.peekKept)
                    window.peekKept = false;
                else
                    window.close();
            } else if (k === Qt.Key_Left || k === Qt.Key_Up) {
                window.step(-1);
            } else if (k === Qt.Key_Right || k === Qt.Key_Down) {
                window.step(1);
            } else if (k === Qt.Key_Home) {
                window.go(0);
            } else if (k === Qt.Key_End) {
                window.go(window.count - 1);
            } else if (k === Qt.Key_PageUp) {
                window.step(-window.side);
            } else if (k === Qt.Key_PageDown) {
                window.step(window.side);
            } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                window.pickCurrent();
            } else if (k === Qt.Key_Space) {
                if (!event.isAutoRepeat) {
                    window.peekHeld = true;
                    window.peekPressedAt = Date.now();
                }
            } else if (k === Qt.Key_F && window.localFiles) {
                window.toggleFavorite(window.currentName);
            } else if (k === Qt.Key_Delete && window.engine) {
                window.unsubscribeCurrent();
            } else if (k === Qt.Key_C && window.engine) {
                window.copyLinkCurrent();
            } else if (k === Qt.Key_I && window.engine) {
                window.setEngineSource(window.workshop ? "installed" : "workshop");
            } else if (k === Qt.Key_S && window.localFiles) {
                window.setSort(window.sorts[(window.sorts.indexOf(window.sort) + 1) % window.sorts.length]);
            } else if (k === Qt.Key_R) {
                window.random();
            } else if (k === Qt.Key_D) {
                window.setDesign(window.nextDesign);
            } else if (k === Qt.Key_V && window.hasMotion) {
                SettingsConfig.wallpaperLivePreview = !SettingsConfig.wallpaperLivePreview;
            } else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
                window.setMode(window.modes[(window.modes.indexOf(window.mode) + (k === Qt.Key_Tab ? 1 : window.modes.length - 1)) % window.modes.length]);
            } else if (k === Qt.Key_Slash && window.online) {
                search.forceActiveFocus();
            } else {
                return;
            }
            event.accepted = true;
        }

        Keys.onReleased: event => {
            if (event.key !== Qt.Key_Space || event.isAutoRepeat || window.choosing)
                return;
            window.peekHeld = false;
            // A tap keeps the peek (or ends a kept one).
            if (Date.now() - window.peekPressedAt < 240)
                window.peekKept = !window.peekKept;
            event.accepted = true;
        }
    }

    // ── The deck ─────────────────────────────────────────────────────────
    Item {
        id: deck
        anchors.fill: parent
        visible: window.design === "deck"

        // Drag anywhere to turn the deck.
        DragHandler {
            id: drag

            property real from: 0

            target: null
            yAxis.enabled: false
            enabled: !window.choosing
            onActiveChanged: {
                if (active) {
                    posAnim.stop();
                    from = window.pos;
                } else {
                    // A flick carries on a little.
                    const v = centroid.velocity.x / (window.stepN * window.handR);
                    window.go(Math.round(window.pos - v * 0.2));
                }
            }
            onActiveTranslationChanged: {
                if (!active || window.count === 0)
                    return;
                window.pos = Math.max(-0.45, Math.min(window.count - 0.55, from - activeTranslation.x / (window.stepN * window.handR)));
                window.currentIndex = Math.max(0, Math.min(window.count - 1, Math.round(window.pos)));
            }
        }

        Repeater {
            id: hand
            model: window.design === "deck" ? window.slots : 0

            Item {
                id: slot

                required property int index
                // The card this slot holds: the one nearest the deck's
                // position of those it can hold (every `slots`-th), so as
                // the deck turns each slot takes a new card out of sight.
                readonly property int idx: index + window.slots * Math.round((window.pos - index) / window.slots)
                readonly property real d: idx - window.pos
                readonly property real ad: Math.abs(d)
                readonly property bool live: idx >= 0 && idx < window.count && ad < window.side + 1
                readonly property var entry: live ? window.displayedWallpapers[idx] : null
                // Out of the hand: the chosen card (drawn by `flight`).
                readonly property bool lifted: window.choosing && !!entry && entry.fileName === window.chosen.fileName
                // Playing in the live preview behind.
                readonly property bool playing: !!entry && backdrop.playing !== "" && backdrop.playing === window.motionOf(entry)
                // 1 for the card in front.
                readonly property real near: Math.max(0, 1 - ad)
                readonly property real dealt: {
                    const t = Math.max(0, Math.min(1, window.deal * (1 + 0.09 * window.side) - 0.09 * ad));
                    return 1 - Math.pow(1 - t, 3);
                }
                readonly property real theta: (d < 0 ? -1 : 1) * (Math.min(ad, 1) * window.step1 + Math.max(0, ad - 1) * window.stepN)
                property real hoverLift: card.hovered && near < 0.5 ? 20 * window.u : 0
                readonly property real r: window.handR + window.lift * near + hoverLift
                // Below its place while dealt or peeking.
                readonly property real lower: (1 - dealt) * (window.cardH * 1.35 + 140 * window.u) + window.peek * (window.cardH * 1.25 + 120 * window.u)

                Behavior on hoverLift {
                    NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
                }

                width: window.cardW
                height: window.cardH
                x: window.pivotX + r * Math.sin(theta) - width / 2
                y: window.pivotY - r * Math.cos(theta) - height / 2 + lower
                rotation: (theta + (1 - dealt) * (d < 0 ? -0.1 : 0.1)) * 180 / Math.PI
                scale: 1 + (window.frontScale - 1) * near
                z: 100 - ad
                opacity: Math.max(0, Math.min(1, window.side + 1 - ad))
                visible: live && opacity > 0.01 && y < window.height && !lifted

                SwatchCard {
                    id: card
                    anchors.fill: parent
                    u: window.u
                    entry: slot.entry
                    picture: window.pictureOf(slot.entry)
                    front: slot.near
                    dim: Math.min(0.3, Math.max(0, slot.ad - 0.6) * 0.065)
                    scheme: window.schemeOf(slot.entry)
                    imageColors: slot.entry && slot.entry.item ? slot.entry.colors : []
                    bare: !!slot.entry && !!slot.entry.workshop
                    current: window.isActive(slot.entry)
                    favourite: window.localFiles && !!slot.entry && WallpaperFavorites.favorites.indexOf(slot.entry.fileName) >= 0
                    saved: window.remote(slot.entry) && window.isSaved(slot.entry)
                    download: window.remote(slot.entry) && window.fetcherOf(slot.entry).downloadingWallpaperId === slot.entry.fileName ? window.fetcherOf(slot.entry).downloadProgress : -1
                    title: window.titleOf(slot.entry)
                    meta: window.metaOf(slot.entry)
                    art: slot.playing && backdrop.motionShown > 0 ? liveTexture : null
                    artAspect: window.width / Math.max(1, window.height)
                    artOpacity: backdrop.motionShown
                    onClicked: {
                        if (slot.idx === window.currentIndex)
                            window.pickCurrent();
                        else
                            window.go(slot.idx);
                    }
                    onDoubleClicked: {
                        window.go(slot.idx);
                        window.pickCurrent();
                    }
                }
            }
        }
    }

    // ── The carousel ─────────────────────────────────────────────────────
    Item {
        id: ringLayer

        anchors.fill: parent
        visible: window.carousel && window.shown > 0

        // The picture behind a little darker, so the ring stands out.
        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: 0.3 * (1 - window.peek) * (1 - window.hush)
        }

        // Drag sideways to turn the ring.
        DragHandler {
            id: ringDrag

            property real from: 0

            target: null
            yAxis.enabled: false
            enabled: !window.choosing
            onActiveChanged: {
                if (active) {
                    posAnim.stop();
                    from = window.pos;
                } else {
                    // A flick carries on a little.
                    window.go(Math.round(window.pos - centroid.velocity.x / window.ringPitch * 0.2));
                }
            }
            onActiveTranslationChanged: {
                if (!active || window.count === 0)
                    return;
                window.pos = Math.max(-0.45, Math.min(window.count - 0.55, from - activeTranslation.x / window.ringPitch));
                window.currentIndex = Math.max(0, Math.min(window.count - 1, Math.round(window.pos)));
            }
        }

        Repeater {
            id: ring
            model: window.carousel ? window.slots : 0

            CarouselCard {
                id: rcard

                required property int index
                // As the deck's slots: the card nearest the ring's position
                // of those this slot can hold.
                readonly property int idx: index + window.slots * Math.round((window.pos - index) / window.slots)
                readonly property real d: idx - window.pos
                readonly property real ad: Math.abs(d)
                readonly property bool live: idx >= 0 && idx < window.count && ad < window.side + 1
                readonly property var entry: live ? window.displayedWallpapers[idx] : null
                readonly property bool chosenOne: window.choosing && !!entry && entry.fileName === window.chosen.fileName
                readonly property bool playing: !!entry && backdrop.playing !== "" && backdrop.playing === window.motionOf(entry)
                // Dealt from the middle out, the ring opening as it is.
                readonly property real dealt: {
                    const t = Math.max(0, Math.min(1, window.deal * (1 + 0.09 * window.side) - 0.09 * ad));
                    return 1 - Math.pow(1 - t, 3);
                }
                // Round the ring, and how far back that is.
                readonly property real phi: d * window.ringStep * (0.3 + 0.7 * dealt)
                readonly property real depth: window.ringR * (1 - Math.cos(phi))
                readonly property real persp: window.ringFocal / (window.ringFocal + depth)
                // Opening over the screen (the chosen one).
                readonly property real open: chosenOne ? window.ringOpen : 0
                property real lit: hovered && front < 0.5 && !window.choosing ? 1 : 0
                // Below its place while dealt or peeking.
                readonly property real lower: (1 - dealt) * (window.ringCardH + 220 * window.u) + window.peek * window.height * 0.75
                readonly property real ringX: window.ringCX + window.ringR * Math.sin(phi) * persp
                readonly property real ringY: window.ringCY + window.ringSink * depth * persp + lower - 16 * window.u * lit
                readonly property real ringScale: persp * (1 + 0.04 * front)

                Behavior on lit {
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }

                x: ringX + (window.width / 2 - ringX) * open - width / 2
                y: ringY + (window.height / 2 - ringY) * open - height / 2
                width: window.ringCardW
                height: window.ringCardH
                scale: ringScale + (window.width / window.ringCardW - ringScale) * open
                // Along the ring's curve on the screen.
                rotation: Math.sin(2 * phi) * 14 * (1 - open)
                transform: Rotation {
                    origin.x: rcard.width / 2
                    origin.y: rcard.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: -Math.sin(rcard.phi) * 50 * (1 - rcard.open)
                }
                z: chosenOne ? 1000 : 100 - depth / 10
                // (Fading as the chosen one opens; it gives way at the end
                // to the preview under it, which is the same picture.)
                opacity: Math.max(0, Math.min(1, window.side + 1 - ad)) * Math.min(1, dealt * 2)
                    * (chosenOne ? (window.backdropShows(entry) ? 1 - Math.max(0, (open - 0.85) / 0.15) : 1) : 1 - Math.pow(window.ringOpen, 2))
                visible: live && opacity > 0.01 && y < window.height

                u: window.u
                source: playing && backdrop.motionShown > 0.99 ? liveTexture : pic
                sourceAspect: playing && backdrop.motionShown > 0.99 ? window.width / Math.max(1, window.height)
                    : window.stretchedOf(entry) ? width / Math.max(1, height) : pic.implicitWidth / Math.max(1, pic.implicitHeight)
                ready: pic.status === Image.Ready || (playing && backdrop.motionShown > 0.99)
                pixelScale: scale
                radius: 16 * window.u * (1 - open)
                front: Math.max(0, 1 - ad) * (1 - open)
                dim: Math.min(0.7, depth / (2 * window.ringR) * 0.8 + 0.06 * Math.min(ad, 1)) * (1 - 0.6 * lit)
                dress: 1 - Math.min(1, open * 4)
                accent: tint.accent
                fill: {
                    const sw = entry ? window.swatchOf(entry) : "";
                    return sw !== "" ? Qt.darker(sw, 2.2) : "#14161a";
                }
                title: window.titleOf(entry)
                meta: window.metaOf(entry)
                current: window.isActive(entry)
                favourite: window.localFiles && !!entry && WallpaperFavorites.favorites.indexOf(entry.fileName) >= 0
                enabled: !window.choosing
                onClicked: {
                    if (idx === window.currentIndex)
                        window.pickCurrent();
                    else
                        window.go(idx);
                }
                onDoubleClicked: {
                    window.go(idx);
                    window.pickCurrent();
                }

                Image {
                    id: pic
                    visible: false
                    source: rcard.entry ? window.pictureOf(rcard.entry) : ""
                    sourceSize: Qt.size(Math.ceil(window.width * 0.6), Math.ceil(window.height * 0.6))
                    fillMode: window.stretchedOf(rcard.entry) ? Image.Stretch : Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                }
            }
        }
    }

    // ── The fan ──────────────────────────────────────────────────────────
    Item {
        id: fanLayer

        anchors.fill: parent
        visible: window.fan && window.shown > 0

        // Drag up or down to turn the fan.
        DragHandler {
            id: fanDrag

            property real from: 0

            target: null
            xAxis.enabled: false
            enabled: !window.choosing
            onActiveChanged: {
                if (active) {
                    posAnim.stop();
                    from = window.pos;
                } else {
                    // A flick carries on a little.
                    window.go(Math.round(window.pos - centroid.velocity.y / window.fanPitch * 0.2));
                }
            }
            onActiveTranslationChanged: {
                if (!active || window.count === 0)
                    return;
                window.pos = Math.max(-0.45, Math.min(window.count - 0.55, from - activeTranslation.y / window.fanPitch));
                window.currentIndex = Math.max(0, Math.min(window.count - 1, Math.round(window.pos)));
            }
        }

        // Click a blade to bring it in front, the one in front to peek (a
        // double-click on any sets it). The wheel goes through to the
        // picture's, which browses.
        MouseArea {
            id: fanMouse

            property int hoveredIdx: -1
            property int clickedIdx: -1

            // The blade under a point: by its angle round the hub, from
            // the way the fan faces.
            function bladeAt(x, y) {
                let psi = Math.atan2(y - window.hubY, window.hubX - x) - window.fanAim;
                psi = Math.atan2(Math.sin(psi), Math.cos(psi));
                for (let i = 0; i < blades.count; i++) {
                    const b = blades.itemAt(i);
                    if (b && b.visible && psi >= b.a0 - window.fanAim && psi < b.a1 - window.fanAim)
                        return b.idx;
                }
                return -1;
            }

            anchors.fill: parent
            hoverEnabled: true
            enabled: !window.choosing
            cursorShape: hoveredIdx >= 0 && hoveredIdx !== window.currentIndex ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPositionChanged: mouse => hoveredIdx = bladeAt(mouse.x, mouse.y)
            onExited: hoveredIdx = -1
            onClicked: mouse => {
                const i = bladeAt(mouse.x, mouse.y);
                if (i >= 0 && i !== window.currentIndex) {
                    window.go(i);
                } else {
                    // (Unless it's the first of a double-click.)
                    clickedIdx = i;
                    peekDelay.restart();
                }
            }
            onDoubleClicked: mouse => {
                peekDelay.stop();
                const i = bladeAt(mouse.x, mouse.y);
                if (i >= 0) {
                    window.go(i);
                    window.pickCurrent();
                }
            }

            Timer {
                id: peekDelay
                interval: 260
                onTriggered: window.togglePeek()
            }
        }

        // The blades, stacked among themselves (the shade, the hub and the
        // caption stay over them).
        Item {
            anchors.fill: parent

            Repeater {
                id: blades
                model: window.fan ? window.slots : 0

                FanWedge {
                    id: blade

                    required property int index
                    // As the deck's slots: the card nearest the fan's position
                    // of those this slot can hold.
                    readonly property int idx: index + window.slots * Math.round((window.pos - index) / window.slots)
                    readonly property real d: idx - window.pos
                    readonly property real ad: Math.abs(d)
                    readonly property bool live: idx >= 0 && idx < window.count && ad < window.side + 1
                    readonly property var entry: live ? window.displayedWallpapers[idx] : null
                    // 1 for the blade in front.
                    readonly property real near: Math.max(0, 1 - ad)
                    readonly property bool chosenOne: window.choosing && !!entry && entry.fileName === window.chosen.fileName
                    readonly property bool hovered: fanMouse.hoveredIdx === idx && !window.choosing && near < 0.5
                    // In front and still (or chosen): the preview under it is
                    // the same picture, sharper, or playing; the blade gives way.
                    readonly property bool backed: !!entry && (chosenOne || (near > 0.98 && !window.choosing)) && window.backdropShows(entry)
                    readonly property string swatch: entry ? window.swatchOf(entry) : ""
                    property real give: backed ? 1 : 0
                    property real lit: hovered ? 1 : 0

                    Behavior on give {
                        NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                    }
                    Behavior on lit {
                        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                    }

                    screenW: window.width
                    screenH: window.height
                    hubX: window.hubX
                    hubY: window.hubY
                    a0: window.fanAim + window.fanAngle(d - 0.5)
                    a1: window.fanAim + window.fanAngle(d + 0.5)
                    visible: live && a1 - a0 > 0.0004 && opacity > 0.01
                    // (A chosen one's neighbours are squeezed out to the hub
                    // rather than faded.)
                    opacity: Math.min(1, window.fold * 3) * (chosenOne ? 1 : 1 - Math.pow(window.fanOpen, 4))
                    source: pic
                    // A stretched one is the whole picture squeezed to the
                    // screen (as the preview under it is), not cut to it.
                    sourceAspect: window.stretchedOf(blade.entry) ? window.width / Math.max(1, window.height) : pic.implicitWidth / Math.max(1, pic.implicitHeight)
                    picture: pic.status === Image.Ready ? 1 : 0
                    solid: 1 - give
                    fill: swatch !== "" ? Qt.darker(swatch, 2.2) : "#14161a"
                    dim: Math.min(0.5, 0.16 + 0.05 * ad) * (1 - near) * (1 - 0.7 * lit)
                    shade: 0.4 * (1 - near)
                    edge0: (0.45 + 0.55 * Math.max(near, lit)) * (1 - window.fanOpen)
                    edge1: Math.max(near, lit) * (1 - window.fanOpen)
                    lineColor: Qt.tint("white", Colors.withAlpha(tint.accent, 0.4))
                    lineWidth: 1.3 * window.u

                    Image {
                        id: pic
                        visible: false
                        source: blade.entry ? window.pictureOf(blade.entry) : ""
                        // Cut to the screen's shape, at a little over half its
                        // size: the blade in front at rest is the full-size
                        // preview under it.
                        sourceSize: Qt.size(Math.ceil(window.width * 0.6), Math.ceil(window.height * 0.6))
                        fillMode: window.stretchedOf(blade.entry) ? Image.Stretch : Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                    }
                }
            }
        }

        // Shade at the head and the foot, over the blades, so the header
        // and the caption read on any picture; it lifts while peeking.
        Rectangle {
            anchors.fill: parent
            opacity: window.shown * (1 - 0.85 * window.peek) * (1 - window.hush)
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.62) }
                GradientStop { position: 0.12; color: Qt.rgba(0, 0, 0, 0.3) }
                GradientStop { position: 0.24; color: Qt.rgba(0, 0, 0, 0.05) }
                GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0) }
                GradientStop { position: 0.8; color: Qt.rgba(0, 0, 0, 0.16) }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.58) }
            }
        }

        FanHub {
            id: hub

            x: window.hubX - width / 2
            y: window.hubY - height / 2
            visible: opacity > 0.01
            opacity: Math.min(1, window.deal * 1.5) * (1 - window.peek) * (1 - window.fanOpen)
            scale: (0.55 + 0.45 * Math.min(1, window.deal * 1.3)) * (window.hubDragging ? 1.08 : hubGrip.containsMouse ? 1.03 : 1)
            u: window.u
            aim: window.fanAim
            held: window.hubDragging
            number: window.count > 0 ? window.currentIndex + 1 : 0
            total: window.count + ((window.wallhaven && Wallhaven.hasMorePages) || (window.workshop && WorkshopWallpapers.hasMore) ? "+" : "")
            label: window.favoritesOnly ? "Favourites" : window.wallhaven ? "Wallhaven" : window.workshop ? "Workshop" : window.engine ? "Engine" : "All wallpapers"
            spin: -window.pos * 12
            accent: tint.accent
            ink: tint.ink
            muted: tint.muted
            surface: tint.surface

            Behavior on scale {
                enabled: window.deal >= 1
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }

            // Drag the dial along the screen's edge; a double-click sends
            // it back to the right edge's middle.
            MouseArea {
                id: hubGrip

                // Where on the dial it was taken, from its middle.
                property real grabX: 0
                property real grabY: 0

                anchors.centerIn: parent
                width: hub.size
                height: width
                hoverEnabled: true
                preventStealing: true
                enabled: !window.choosing
                cursorShape: window.hubDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                onPressed: mouse => {
                    const p = mapToItem(fanLayer, mouse.x, mouse.y);
                    grabX = p.x - window.hubX;
                    grabY = p.y - window.hubY;
                    window.hubDragX = window.hubX;
                    window.hubDragY = window.hubY;
                    window.hubDragging = true;
                }
                onPositionChanged: mouse => {
                    if (!pressed)
                        return;
                    const p = mapToItem(fanLayer, mouse.x, mouse.y);
                    window.hubDragX = p.x - grabX;
                    window.hubDragY = p.y - grabY;
                }
                onReleased: window.placeHub()
                onCanceled: window.placeHub()
                onDoubleClicked: {
                    window.hubDragging = false;
                    SettingsConfig.wallpaperFanHubX = 1;
                    SettingsConfig.wallpaperFanHubY = 0.5;
                }
            }
        }

        // The blade in front: its name, and what it is.
        Column {
            x: window.footRight ? window.width - width - 48 * window.u : 48 * window.u
            y: actions.y - height - 16 * window.u
            width: Math.min(implicitWidth, window.footRoom)
            spacing: 4 * window.u
            visible: window.count > 0 && opacity > 0.01
            opacity: Math.max(0, window.deal * 1.6 - 0.6) * (1 - window.peek) * (1 - window.hush)

            StyledText {
                x: window.footRight ? parent.width - width : 0
                width: Math.min(implicitWidth, window.footRoom)
                text: window.titleOf(window.currentEntry)
                elide: Text.ElideRight
                font.pixelSize: 26 * window.u
                font.weight: Font.Bold
                color: "white"
            }

            StyledText {
                x: window.footRight ? parent.width - width : 0
                width: Math.min(implicitWidth, window.footRoom)
                text: window.metaOf(window.currentEntry)
                elide: Text.ElideRight
                font.pixelSize: 12 * window.u
                color: Colors.withAlpha("white", 0.72)
            }
        }
    }

    // ── Above the card in front: what Enter does ─────────────────────────
    Row {
        id: actions

        readonly property var entry: window.currentEntry
        readonly property var fetcher: window.fetcherOf(entry)
        readonly property bool active: window.isActive(entry)
        readonly property bool mine: window.remote(entry) && fetcher.downloadingWallpaperId === entry.fileName
        readonly property bool busy: window.remote(entry) && fetcher.downloadingWallpaperId !== "" && !mine
        readonly property bool saved: window.isSaved(entry)
        readonly property bool failed: window.remote(entry) && window.lastDownload === entry.fileName
            && fetcher.downloadError !== "" && fetcher.downloadingWallpaperId === ""
        readonly property bool fav: window.localFiles && !!entry && WallpaperFavorites.favorites.indexOf(entry.fileName) >= 0
        // Subscribed on Steam, its download not begun.
        readonly property bool subscribing: mine && !!entry.workshop && WorkshopWallpapers.subscribing

        // Over the card in front, or the fan's foot on the left.
        x: !window.fan ? Math.round((parent.width - width) / 2)
            : window.footRight ? parent.width - width - 48 * window.u : 48 * window.u
        y: window.fan ? window.height - height - 44 * window.u + (1 - window.deal) * 40 * window.u + window.peek * 30 * window.u
            : window.carousel ? window.ringCY + window.ringCardH * 0.54 + 26 * window.u + (1 - window.deal) * 40 * window.u + window.peek * 30 * window.u
            : window.frontTop - height - 20 * window.u + (1 - window.deal) * 60 * window.u + window.peek * 40 * window.u
        spacing: 8 * window.u
        // Faded out is gone too: no clicking a button you can't see.
        visible: window.count > 0 && !!entry && opacity > 0.05
        opacity: Math.max(0, window.deal * 1.6 - 0.6) * (1 - window.peek) * (1 - window.hush)

        ClickableRect {
            id: favButton
            visible: window.localFiles
            width: 40 * window.u
            height: 40 * window.u
            radius: height / 2
            color: favButton.hovered ? Colors.withAlpha(tint.surface, 0.95) : Colors.withAlpha(tint.surface, 0.78)
            border.width: 1
            border.color: Colors.withAlpha(tint.ink, 0.14)
            cursorShape: Qt.PointingHandCursor
            onClicked: window.toggleFavorite(window.currentName)

            Glyph {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 1
                text: "favorite"
                filled: actions.fav
                font.pixelSize: 20 * window.u
                color: actions.fav ? "#ff5c7a" : tint.ink
            }
        }

        ClickableRect {
            id: setButton

            readonly property bool idle: !actions.active && !actions.mine && !actions.busy

            width: setRow.implicitWidth + 32 * window.u
            height: 40 * window.u
            radius: height / 2
            clip: true
            color: actions.active ? Colors.withAlpha(tint.surface, 0.82)
                : actions.mine || actions.busy ? Colors.withAlpha(tint.accent, 0.35)
                : setButton.hovered ? Qt.lighter(tint.accent, 1.08) : tint.accent
            border.width: actions.active ? 1 : 0
            border.color: Colors.withAlpha(tint.ink, 0.14)
            cursorShape: idle ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: window.pickCurrent()

            // Download progress fills the button.
            Rectangle {
                visible: actions.mine
                width: parent.width * actions.fetcher.downloadProgress
                height: parent.height
                color: tint.accent

                Behavior on width {
                    NumberAnimation { duration: 200 }
                }
            }

            Row {
                id: setRow
                anchors.centerIn: parent
                spacing: 8 * window.u

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: actions.active ? "check_circle" : actions.mine || actions.busy ? "downloading"
                        : actions.failed ? "refresh" : actions.saved ? "wallpaper" : "download"
                    filled: actions.active
                    font.pixelSize: 19 * window.u
                    color: actions.active ? tint.accent : tint.accentInk
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: actions.active ? "On your desktop"
                        : actions.subscribing ? "Subscribing on Steam…"
                        : actions.mine ? "Downloading " + Math.round(actions.fetcher.downloadProgress * 100) + "%"
                        : actions.busy ? "Another download running…"
                        : actions.failed ? "Download failed · retry"
                        : actions.saved ? "Set wallpaper"
                        : actions.entry && actions.entry.workshop ? "Subscribe & set" : "Download & set"
                    font.pixelSize: 14 * window.u
                    font.weight: Font.DemiBold
                    color: actions.active ? tint.ink : tint.accentInk
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: setButton.idle
                    width: enterKey.implicitWidth + 10 * window.u
                    height: 20 * window.u
                    radius: DesktopTheme.rad(6) * window.u
                    color: Colors.withAlpha(tint.accentInk, 0.14)

                    StyledText {
                        id: enterKey
                        anchors.centerIn: parent
                        text: "⏎"
                        font.pixelSize: 12 * window.u
                        font.weight: Font.Bold
                        color: tint.accentInk
                    }
                }
            }
        }

        // Copy the wallpaper's Steam Workshop link.
        ClickableRect {
            id: linkButton

            readonly property string itemId: window.workshopIdOf(actions.entry)
            readonly property bool copied: itemId !== "" && window.linkCopied === itemId

            visible: itemId !== ""
            width: copied ? linkRow.implicitWidth + 28 * window.u : 40 * window.u
            height: 40 * window.u
            radius: height / 2
            clip: true
            color: linkButton.hovered ? Colors.withAlpha(tint.surface, 0.95) : Colors.withAlpha(tint.surface, 0.78)
            border.width: 1
            border.color: Colors.withAlpha(tint.ink, 0.14)
            cursorShape: Qt.PointingHandCursor
            onClicked: window.copyLinkCurrent()

            Behavior on width {
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }

            Row {
                id: linkRow
                anchors.centerIn: parent
                spacing: 8 * window.u

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: linkButton.copied ? "check" : "link"
                    font.pixelSize: 20 * window.u
                    color: linkButton.copied ? tint.accent : tint.ink
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: linkButton.copied
                    text: "Workshop link copied"
                    font.pixelSize: 13 * window.u
                    font.weight: Font.DemiBold
                    color: tint.ink
                }
            }
        }

        // Unsubscribe on Steam (a subscribed wallpaper): asks first.
        ClickableRect {
            id: unsubButton

            readonly property string itemId: window.subscriptionOf(actions.entry)
            readonly property bool armed: itemId !== "" && window.unsubArmed === itemId
            readonly property bool working: itemId !== "" && WorkshopWallpapers.unsubscribingId === itemId
            readonly property string label: working ? "Unsubscribing…"
                : armed && actions.active ? "It's on your desktop: set another first"
                : armed ? "Unsubscribe on Steam? Again to confirm" : ""

            visible: itemId !== ""
            width: label !== "" ? unsubRow.implicitWidth + 28 * window.u : 40 * window.u
            height: 40 * window.u
            radius: height / 2
            clip: true
            color: armed && !actions.active ? (unsubButton.hovered ? Qt.lighter("#c8414b", 1.08) : "#c8414b")
                : unsubButton.hovered ? Colors.withAlpha(tint.surface, 0.95) : Colors.withAlpha(tint.surface, 0.78)
            border.width: armed && !actions.active ? 0 : 1
            border.color: Colors.withAlpha(tint.ink, 0.14)
            cursorShape: working ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: window.unsubscribeCurrent()

            Behavior on width {
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }

            Row {
                id: unsubRow
                anchors.centerIn: parent
                spacing: 8 * window.u

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: unsubButton.working ? "hourglass_top" : "remove_circle"
                    font.pixelSize: 20 * window.u
                    color: unsubButton.armed && !actions.active ? "white" : tint.ink
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: unsubButton.label !== ""
                    text: unsubButton.label
                    font.pixelSize: 13 * window.u
                    font.weight: Font.DemiBold
                    color: unsubButton.armed && !actions.active ? "white" : tint.ink
                }
            }
        }

        // Optimize a video wallpaper for the screen (re-encoded smaller, at
        // the engine's frame rate: WorkshopWallpapers.optimize), or go back
        // to the original (asks first).
        ClickableRect {
            id: optimizeButton

            readonly property string dir: actions.entry && actions.entry.engine && actions.entry.engine.type === "video" ? actions.entry.engine.dir : ""
            readonly property var probe: dir !== "" ? WorkshopWallpapers.probes[dir] ?? null : null
            readonly property bool working: dir !== "" && WorkshopWallpapers.optimizingDir === dir
            readonly property bool done: !!probe && !!probe.optimized
            readonly property bool offer: !!probe && !!probe.video && !!probe.target && !done
            readonly property bool armed: done && window.originalArmed === dir
            readonly property bool idle: WorkshopWallpapers.optimizingDir === ""

            function res(v) {
                return v ? (v.height >= 2100 ? "4K" : v.height + "p") + Math.round(v.fps) : "";
            }
            function mb(v) {
                return Math.round(v.size / 1048576) + " MB";
            }

            readonly property string label: working ? "Optimizing " + Math.round(WorkshopWallpapers.optimizeProgress * 100) + "%"
                : armed ? "Back to the original " + res(probe.source) + "? Again to confirm"
                : done ? "Optimized · " + res(probe.optimized) + " · " + mb(probe.source) + " → " + mb(probe.optimized)
                : offer ? "Optimize " + res(probe.source) + " → " + res(probe.target)
                : ""

            onDirChanged: {
                if (dir !== "")
                    WorkshopWallpapers.probe(dir);
            }
            Component.onCompleted: {
                if (dir !== "")
                    WorkshopWallpapers.probe(dir);
            }

            visible: working || done || offer
            width: optRow.implicitWidth + 28 * window.u
            height: 40 * window.u
            radius: height / 2
            clip: true
            color: armed ? (optimizeButton.hovered ? Qt.lighter("#c8414b", 1.08) : "#c8414b")
                : optimizeButton.hovered && idle ? Colors.withAlpha(tint.surface, 0.95) : Colors.withAlpha(tint.surface, 0.78)
            border.width: armed ? 0 : 1
            border.color: Colors.withAlpha(tint.ink, 0.14)
            cursorShape: idle ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: window.optimizeCurrent()

            Behavior on width {
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }

            // Progress fills the button.
            Rectangle {
                visible: optimizeButton.working
                width: parent.width * WorkshopWallpapers.optimizeProgress
                height: parent.height
                color: Colors.withAlpha(tint.accent, 0.45)

                Behavior on width {
                    NumberAnimation { duration: 200 }
                }
            }

            Row {
                id: optRow
                anchors.centerIn: parent
                spacing: 8 * window.u

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: optimizeButton.working ? "hourglass_top" : optimizeButton.armed ? "undo" : optimizeButton.done ? "check_circle" : "compress"
                    font.pixelSize: 20 * window.u
                    color: optimizeButton.armed ? "white" : optimizeButton.done ? tint.accent : tint.ink
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: optimizeButton.label
                    font.pixelSize: 13 * window.u
                    font.weight: Font.DemiBold
                    color: optimizeButton.armed ? "white" : tint.ink
                }
            }
        }
    }

    // ── The head: title, sources, order, the ribbon ──────────────────────
    component Glass: Rectangle {
        color: Colors.withAlpha(tint.surface, 0.8)
        border.width: 1
        border.color: Colors.withAlpha(tint.ink, 0.12)
        radius: DesktopTheme.rad(20) * window.u
    }

    // A row of choices in a glass pill.
    component Segments: Glass {
        id: segs

        property var options: []
        property string value
        signal picked(string key)

        width: segRow.implicitWidth + 8 * window.u
        height: 40 * window.u
        radius: DesktopTheme.rad(20) * window.u

        Row {
            id: segRow
            anchors.centerIn: parent
            spacing: 2 * window.u

            Repeater {
                model: segs.options

                ClickableRect {
                    id: seg

                    required property var modelData
                    readonly property bool current: segs.value === modelData.key

                    width: segLabel.implicitWidth + 28 * window.u
                    height: 32 * window.u
                    radius: DesktopTheme.rad(16) * window.u
                    color: current ? tint.accent : seg.hovered ? Colors.withAlpha(tint.ink, 0.08) : "transparent"
                    cursorShape: Qt.PointingHandCursor
                    onClicked: segs.picked(modelData.key)

                    Row {
                        id: segLabel
                        anchors.centerIn: parent
                        spacing: 6 * window.u

                        Glyph {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !!seg.modelData.icon
                            text: seg.modelData.icon ?? ""
                            filled: seg.current
                            font.pixelSize: 17 * window.u
                            color: seg.current ? tint.accentInk : tint.muted
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: seg.modelData.label + (seg.modelData.key === "favorites" ? "  " + WallpaperFavorites.favorites.length : "")
                            font.pixelSize: 13 * window.u
                            font.weight: Font.DemiBold
                            color: seg.current ? tint.accentInk : tint.ink
                        }
                    }
                }
            }
        }
    }

    component RoundButton: ClickableRect {
        id: rb

        property string icon
        // A toggle that's on: filled with the accent.
        property bool checked: false

        width: 40 * window.u
        height: 40 * window.u
        radius: height / 2
        color: rb.checked ? (rb.hovered ? Qt.lighter(tint.accent, 1.08) : tint.accent)
            : rb.hovered ? Colors.withAlpha(tint.surface, 0.95) : Colors.withAlpha(tint.surface, 0.8)
        border.width: rb.checked ? 0 : 1
        border.color: Colors.withAlpha(tint.ink, 0.12)
        cursorShape: Qt.PointingHandCursor

        Glyph {
            anchors.centerIn: parent
            text: rb.icon
            font.pixelSize: 19 * window.u
            color: rb.checked ? tint.accentInk : tint.ink
        }
    }

    Item {
        id: head

        x: 40 * window.u
        y: 28 * window.u - (1 - window.shown) * 18 * window.u - Math.max(window.peek, window.hush) * 24 * window.u
        width: parent.width - 80 * window.u
        height: 44 * window.u
        opacity: window.shown * (1 - window.peek) * (1 - window.hush)
        visible: opacity > 0.01

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12 * window.u

            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                text: window.designIcons[window.design]
                filled: true
                font.pixelSize: 28 * window.u
                color: tint.accent
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter

                StyledText {
                    text: "Wallpapers"
                    font.pixelSize: 21 * window.u
                    font.weight: Font.Bold
                    color: "white"
                }

                StyledText {
                    text: window.count === 0 ? "" : (window.currentIndex + 1) + " of " + window.count
                        + ((window.wallhaven && Wallhaven.hasMorePages) || (window.workshop && WorkshopWallpapers.hasMore) ? "+" : "")
                        + (window.wallhaven ? "  ·  wallhaven.cc" : window.workshop ? "  ·  Steam Workshop" : window.engine ? "  ·  installed from Steam"
                            : window.sort === "colour" ? "  ·  by colour" : window.sort === "newest" ? "  ·  newest first" : "  ·  by name")
                    font.pixelSize: 12 * window.u
                    color: Colors.withAlpha("white", 0.72)
                }
            }
        }

        Segments {
            anchors.centerIn: parent
            options: [
                { key: "local", label: "Local", icon: "photo_library" },
                { key: "favorites", label: "Favourites", icon: "favorite" },
                { key: "wallhaven", label: "Wallhaven", icon: "travel_explore" },
                { key: "engine", label: "Wallpaper Engine", icon: "animation" }
            ]
            value: window.mode
            onPicked: key => window.setMode(key)
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8 * window.u

            // Reading colours (the first time, or new wallpapers).
            Glass {
                anchors.verticalCenter: parent.verticalCenter
                visible: !window.online && WallpaperSwatches.scanning
                width: readingRow.implicitWidth + 24 * window.u
                height: 40 * window.u

                Row {
                    id: readingRow
                    anchors.centerIn: parent
                    spacing: 8 * window.u

                    Spinner {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14 * window.u
                        arcColor: tint.accent
                        running: parent.parent.visible
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Reading colours  " + WallpaperSwatches.read + " / " + WallpaperSwatches.total
                        font.pixelSize: 12 * window.u
                        color: tint.muted
                    }
                }
            }

            // Wallpaper Engine: installed, or the Workshop.
            Segments {
                anchors.verticalCenter: parent.verticalCenter
                visible: window.engine
                options: [
                    { key: "installed", label: "Installed", icon: "download_done" },
                    { key: "workshop", label: "Workshop", icon: "storefront" }
                ]
                value: window.engineSource
                onPicked: key => window.setEngineSource(key)
            }

            Segments {
                anchors.verticalCenter: parent.verticalCenter
                visible: window.localFiles
                options: [
                    { key: "name", label: "Name", icon: "sort_by_alpha" },
                    { key: "colour", label: "Colour", icon: "palette" },
                    { key: "newest", label: "Newest", icon: "schedule" }
                ]
                value: window.sort
                onPicked: key => window.setSort(key)
            }

            StyledTextField {
                id: search
                anchors.verticalCenter: parent.verticalCenter
                visible: window.online
                width: 280 * window.u
                height: 40 * window.u
                radius: DesktopTheme.rad(20) * window.u
                backgroundColor: Colors.withAlpha(tint.surface, 0.8)
                borderColor: Colors.withAlpha(tint.ink, 0.12)
                focusBorderColor: tint.accent
                color: tint.ink
                placeholderTextColor: tint.muted
                placeholderText: window.workshop ? "Search the Workshop  ( / )" : "Search Wallhaven  ( / )"
                font.pixelSize: 13 * window.u
                leftPadding: 16 * window.u
                text: window.workshop ? WorkshopWallpapers.search : Wallhaven.currentSearchText
                onAccepted: {
                    if (window.workshop)
                        WorkshopWallpapers.updateSearch(text);
                    else
                        Wallhaven.updateSearch(text);
                    keys.forceActiveFocus();
                }
                Keys.onEscapePressed: keys.forceActiveFocus()
            }

            RoundButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "settings"
                onClicked: window.setSettingsOpen(!window.settingsOpen)
            }

            // The live preview: videos and animated pictures play.
            RoundButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: !window.online && window.hasMotion
                icon: window.live ? "motion_photos_on" : "motion_photos_off"
                checked: window.live
                onClicked: SettingsConfig.wallpaperLivePreview = !SettingsConfig.wallpaperLivePreview
            }

            // The look: on to the next (D): its glyph the one shown, lit
            // for any but the deck.
            RoundButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: window.designIcons[window.design]
                checked: window.design !== "deck"
                onClicked: window.setDesign(window.nextDesign)
            }

            RoundButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "visibility"
                onClicked: window.togglePeek()
            }

            RoundButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "close"
                onClicked: window.close()
            }
        }
    }

    SpectrumRibbon {
        id: ribbon

        // Its glimpse hangs over the hints and filters.
        z: 5
        x: head.x
        y: head.y + head.height + 18 * window.u
        width: head.width
        opacity: head.opacity
        visible: window.count > 0 && opacity > 0.01
        u: window.u
        pos: window.pos
        span: window.side
        accent: tint.accent
        ink: "white"
        colors: {
            WallpaperSwatches.revision;
            return window.displayedWallpapers.map(e => window.swatchOf(e));
        }
        favourites: {
            if (!window.localFiles || window.favoritesOnly)
                return [];
            const favs = WallpaperFavorites.favorites;
            const out = [];
            window.displayedWallpapers.forEach((e, i) => {
                if (favs.indexOf(e.fileName) >= 0)
                    out.push(i);
            });
            return out;
        }
        activeIndex: window.displayedWallpapers.findIndex(e => window.isActive(e))
        thumbs: window.displayedWallpapers.map(e => window.pictureOf(e))
        names: window.displayedWallpapers.map(e => e.item ? "wallhaven " + e.fileName : e.title || e.fileName)
        onScrub: index => {
            posAnim.stop();
            window.pos = index;
            window.currentIndex = Math.round(index);
        }
        onSettle: index => window.go(index)
    }

    // Under the ribbon: Wallhaven's filters, or the keys.
    Flow {
        id: filters

        x: head.x
        y: ribbon.y + ribbon.height + 14 * window.u
        width: head.width
        spacing: 8 * window.u
        visible: window.wallhaven && opacity > 0.01
        opacity: head.opacity

        component Chip: ClickableRect {
            id: chip

            property string label
            property bool active
            property bool danger: false

            width: chipText.implicitWidth + 22 * window.u
            height: 30 * window.u
            radius: DesktopTheme.rad(15) * window.u
            color: active ? (danger ? Colors.error : tint.accent) : chip.hovered ? Colors.withAlpha(tint.surface, 0.95) : Colors.withAlpha(tint.surface, 0.72)
            border.width: active ? 0 : 1
            border.color: Colors.withAlpha(tint.ink, 0.1)
            cursorShape: Qt.PointingHandCursor

            StyledText {
                id: chipText
                anchors.centerIn: parent
                text: chip.label
                font.pixelSize: 12 * window.u
                font.weight: Font.Medium
                color: chip.active ? (chip.danger ? Colors.on_error : tint.accentInk) : tint.ink
            }
        }

        component Gap: Item {
            width: 8 * window.u
            height: 30 * window.u
        }

        Repeater {
            model: [["Recent", "date_added"], ["Hot", "toplist"], ["Views", "views"], ["Favs", "favorites"], ["Random", "random"], ["Relevant", "relevance"]]

            Chip {
                required property var modelData
                label: modelData[0]
                active: SettingsConfig.wallhavenSorting === modelData[1]
                onClicked: SettingsConfig.wallhavenSorting = modelData[1]
            }
        }

        Repeater {
            model: SettingsConfig.wallhavenSorting === "toplist" ? ["1d", "3d", "1w", "1M", "3M", "6M", "1y"] : []

            Chip {
                required property string modelData
                label: modelData
                active: SettingsConfig.wallhavenTopRange === modelData
                onClicked: SettingsConfig.wallhavenTopRange = modelData
            }
        }

        Chip {
            label: SettingsConfig.wallhavenOrder === "desc" ? "↓" : "↑"
            onClicked: SettingsConfig.wallhavenOrder = SettingsConfig.wallhavenOrder === "desc" ? "asc" : "desc"
        }

        Gap {}

        Repeater {
            model: [["General", 0], ["Anime", 1], ["People", 2]]

            Chip {
                required property var modelData
                label: modelData[0]
                active: SettingsConfig.wallhavenCategories[modelData[1]] === "1"
                onClicked: {
                    const c = SettingsConfig.wallhavenCategories.split("");
                    c[modelData[1]] = c[modelData[1]] === "1" ? "0" : "1";
                    if (c.includes("1"))
                        SettingsConfig.wallhavenCategories = c.join("");
                }
            }
        }

        Gap {}

        Repeater {
            model: SettingsConfig.wallhavenApiKey.length > 0 ? [["SFW", 0], ["Sketchy", 1], ["NSFW", 2]] : [["SFW", 0], ["Sketchy", 1]]

            Chip {
                required property var modelData
                label: modelData[0]
                danger: modelData[1] === 2
                active: SettingsConfig.wallhavenPurity[modelData[1]] === "1"
                onClicked: {
                    const p = SettingsConfig.wallhavenPurity.split("");
                    p[modelData[1]] = p[modelData[1]] === "1" ? "0" : "1";
                    if (p.includes("1"))
                        SettingsConfig.wallhavenPurity = p.join("");
                }
            }
        }
    }

    // The Workshop's: the order (trending over how long), the kinds
    // linux-wallpaperengine draws, and the age ratings.
    Flow {
        id: workshopFilters

        x: head.x
        y: ribbon.y + ribbon.height + 14 * window.u
        width: head.width
        spacing: 8 * window.u
        visible: window.workshop && opacity > 0.01
        opacity: head.opacity

        // Toggles one tag of a set, keeping at least one.
        function toggled(list, tag) {
            const next = list.indexOf(tag) >= 0 ? list.filter(t => t !== tag) : list.concat([tag]);
            return next.length > 0 ? next : list;
        }

        Repeater {
            model: [["Trending", "trend"], ["Top rated", "top"], ["Most subscribed", "popular"], ["Newest", "recent"], ["Updated", "updated"]]

            Chip {
                required property var modelData
                label: modelData[0]
                active: WorkshopWallpapers.sort === modelData[1]
                onClicked: WorkshopWallpapers.setFilters({ workshopSort: modelData[1] })
            }
        }

        Repeater {
            model: WorkshopWallpapers.sort === "trend" ? [["Today", 1], ["Week", 7], ["Month", 30], ["3 months", 90], ["Year", 365]] : []

            Chip {
                required property var modelData
                label: modelData[0]
                active: WorkshopWallpapers.days === modelData[1]
                onClicked: WorkshopWallpapers.setFilters({ workshopDays: modelData[1] })
            }
        }

        Gap {}

        Repeater {
            model: ["Scene", "Video", "Web"]

            Chip {
                required property string modelData
                label: modelData
                active: WorkshopWallpapers.types.indexOf(modelData) >= 0
                onClicked: WorkshopWallpapers.setFilters({ workshopTypes: workshopFilters.toggled(WorkshopWallpapers.types, modelData) })
            }
        }

        Gap {}

        Repeater {
            model: ["Everyone", "Questionable", "Mature"]

            Chip {
                required property string modelData
                label: modelData
                danger: modelData === "Mature"
                active: WorkshopWallpapers.ratings.indexOf(modelData) >= 0
                onClicked: WorkshopWallpapers.setFilters({ workshopRatings: workshopFilters.toggled(WorkshopWallpapers.ratings, modelData) })
            }
        }
    }

    Glass {
        anchors.horizontalCenter: parent.horizontalCenter
        y: ribbon.y + ribbon.height + 14 * window.u
        visible: !window.online && window.count > 0 && opacity > 0.01
        opacity: head.opacity
        width: hints.implicitWidth + 28 * window.u
        height: 28 * window.u
        color: Colors.withAlpha(tint.surface, 0.6)

        StyledText {
            id: hints
            anchors.centerIn: parent
            text: (window.fan ? "↑↓" : "←→") + " or wheel browse  ·  Enter set  ·  " + (window.localFiles ? "F favourite  ·  S sort  ·  " : "") + "R random  ·  Space peek  ·  "
                + (window.hasMotion ? "V live preview  ·  " : "") + (window.engine ? "I Workshop  ·  C copy link  ·  Del unsubscribe  ·  " : "") + "D " + window.designNames[window.nextDesign] + "  ·  Tab source  ·  Esc close"
            font.pixelSize: 12 * window.u
            color: Colors.withAlpha(tint.ink, 0.78)
        }
    }

    // ── Loading, empty, peeking ──────────────────────────────────────────
    // Where notes go on the right, under the ribbon and any filters.
    readonly property real notesY: (wallhaven ? filters.y + filters.height : workshop ? workshopFilters.y + workshopFilters.height : ribbon.y + ribbon.height) + 16 * u

    // Why a Workshop wallpaper couldn't be had (Steam not running, …), or
    // linux-wallpaperengine missing.
    Glass {
        id: engineNote

        anchors.right: parent.right
        anchors.rightMargin: 40 * window.u
        y: window.notesY + (backdrop.failed || (backdrop.loading && backdrop.upgrading) ? 44 * window.u : 0)
        visible: window.engine && window.shown > 0.5 && !window.choosing && window.count > 0 && message.length > 0

        // About the card in front: what linux-wallpaperengine couldn't do
        // with it this session, or is known not to (a 3D scene).
        readonly property string problem: {
            const e = window.currentEntry;
            if (!e || !e.engine)
                return "";
            return WallpaperEngine.problemOf(e.engine.dir) || e.engine.problem || "";
        }
        readonly property string message: WorkshopWallpapers.playerInstalled === false ? "linux-wallpaperengine isn't installed: only a still is shown"
            : problem !== "" ? problem + ". Its still is shown instead."
            : WorkshopWallpapers.unsubscribeError !== "" ? WorkshopWallpapers.unsubscribeError
            : WorkshopWallpapers.optimizeError !== "" ? WorkshopWallpapers.optimizeError
            : WorkshopWallpapers.downloadError !== "" && WorkshopWallpapers.downloadingWallpaperId === "" ? WorkshopWallpapers.downloadError
            : WorkshopWallpapers.error !== "" && WorkshopWallpapers.error !== "nokey" && window.workshop ? WorkshopWallpapers.error : ""

        width: Math.min(engineNoteRow.implicitWidth + 24 * window.u, 520 * window.u)
        height: engineNoteRow.implicitHeight + 16 * window.u

        Row {
            id: engineNoteRow
            anchors.centerIn: parent
            spacing: 8 * window.u

            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                text: "error"
                font.pixelSize: 16 * window.u
                color: tint.ink
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 460 * window.u)
                text: engineNote.message
                wrapMode: Text.Wrap
                font.pixelSize: 12 * window.u
                color: tint.ink
            }
        }
    }
    // Full resolution on its way (Wallhaven), in the corner so the picture
    // stays in view.
    Glass {
        anchors.right: parent.right
        anchors.rightMargin: 40 * window.u
        y: window.notesY
        visible: backdrop.loading && backdrop.upgrading && window.shown > 0.5 && !window.choosing
        width: hiresRow.implicitWidth + 24 * window.u
        height: 34 * window.u

        Row {
            id: hiresRow
            anchors.centerIn: parent
            spacing: 8 * window.u

            Spinner {
                anchors.verticalCenter: parent.verticalCenter
                width: 14 * window.u
                arcColor: tint.accent
                running: parent.parent.visible
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: "Full resolution" + (backdrop.progress > 0.01 ? "  " + Math.round(backdrop.progress * 100) + "%" : "…")
                font.pixelSize: 12 * window.u
                color: tint.ink
            }
        }
    }

    Glass {
        anchors.right: parent.right
        anchors.rightMargin: 40 * window.u
        y: window.notesY
        visible: backdrop.failed && window.shown > 0.5 && !window.choosing
        width: failedRow.implicitWidth + 24 * window.u
        height: 34 * window.u

        Row {
            id: failedRow
            anchors.centerIn: parent
            spacing: 8 * window.u

            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                text: "broken_image"
                font.pixelSize: 16 * window.u
                color: tint.ink
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: "Couldn't load this picture"
                font.pixelSize: 12 * window.u
                color: tint.ink
            }
        }
    }

    // Nothing to deal.
    Column {
        anchors.centerIn: parent
        visible: window.count === 0 && window.shown > 0
        opacity: window.shown
        spacing: 12 * window.u

        readonly property bool busy: (window.wallhaven && Wallhaven.isFetchingOnline) || (window.workshop && WorkshopWallpapers.fetching)
            || (window.engine && !window.workshop && !WorkshopWallpapers.scanned)
        // The Workshop without a Steam Web API key.
        readonly property bool noKey: window.workshop && WorkshopWallpapers.error === "nokey"

        Spinner {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: parent.busy
            width: 40 * window.u
            arcColor: tint.accent
            running: visible
        }

        Glyph {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !parent.busy
            text: window.wallhaven ? (Wallhaven.onlineError ? "cloud_off" : "travel_explore")
                : window.workshop ? (parent.noKey ? "key" : WorkshopWallpapers.error ? "cloud_off" : "storefront")
                : window.engine ? (WorkshopWallpapers.playerInstalled === false ? "extension_off" : "animation")
                : window.favoritesOnly ? "heart_plus" : "hide_image"
            font.pixelSize: 52 * window.u
            color: "white"
            opacity: 0.85
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            horizontalAlignment: Text.AlignHCenter
            text: window.wallhaven ? (Wallhaven.onlineError || (Wallhaven.isFetchingOnline ? "Searching Wallhaven…" : "No results"))
                : window.workshop ? (parent.noKey ? "Browsing the Workshop needs a Steam Web API key"
                    : WorkshopWallpapers.error || (WorkshopWallpapers.fetching ? "Searching the Workshop…" : "No results"))
                : window.engine ? (!WorkshopWallpapers.scanned ? "Looking through your Steam library…"
                    : "No Wallpaper Engine wallpapers in your Steam library yet"
                        + (WorkshopWallpapers.playerInstalled === false ? "\n(and linux-wallpaperengine isn't installed to draw them)" : ""))
                : window.favoritesOnly ? "No favourites yet: press F on a wallpaper you like" : "No wallpapers in " + WallpaperEngine.tildeHome(WallpaperEngine.dir)
            font.pixelSize: 16 * window.u
            color: "white"
        }

        // Wallpaper Engine: to the Workshop, or to the key it needs.
        ClickableRect {
            id: engineButton
            anchors.horizontalCenter: parent.horizontalCenter
            visible: window.engine && !parent.busy && !window.settingsOpen && (!window.workshop || parent.noKey)
            width: engineButtonRow.implicitWidth + 32 * window.u
            height: 40 * window.u
            radius: height / 2
            color: engineButton.hovered ? Qt.lighter(tint.accent, 1.08) : tint.accent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (window.workshop)
                    window.setSettingsOpen(true);
                else
                    window.setEngineSource("workshop");
            }

            Row {
                id: engineButtonRow
                anchors.centerIn: parent
                spacing: 8 * window.u

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: window.workshop ? "key" : "storefront"
                    font.pixelSize: 18 * window.u
                    color: tint.accentInk
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: window.workshop ? "Add the key in settings" : "Browse the Workshop"
                    font.pixelSize: 14 * window.u
                    font.weight: Font.DemiBold
                    color: tint.accentInk
                }
            }
        }

        ClickableRect {
            id: folderButton
            anchors.horizontalCenter: parent.horizontalCenter
            visible: window.mode === "local" && !window.settingsOpen
            width: folderRow.implicitWidth + 32 * window.u
            height: 40 * window.u
            radius: height / 2
            color: folderButton.hovered ? Qt.lighter(tint.accent, 1.08) : tint.accent
            cursorShape: Qt.PointingHandCursor
            onClicked: window.setSettingsOpen(true)

            Row {
                id: folderRow
                anchors.centerIn: parent
                spacing: 8 * window.u

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "folder_open"
                    font.pixelSize: 18 * window.u
                    color: tint.accentInk
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Choose another folder"
                    font.pixelSize: 14 * window.u
                    font.weight: Font.DemiBold
                    color: tint.accentInk
                }
            }
        }
    }

    // The gear's settings, under the head on the right.
    PickerSettings {
        id: settingsCard

        anchors.right: parent.right
        anchors.rightMargin: 40 * window.u
        y: head.y + head.height + 12 * window.u
        z: 10
        visible: window.settingsOpen && head.visible
        opacity: head.opacity
        u: window.u
        surface: tint.surface
        ink: tint.ink
        muted: tint.muted
        accent: tint.accent
        accentInk: tint.accentInk
        wallpaperCount: window.allWallpapers.length
        engineMode: window.engine
        onCloseRequested: window.setSettingsOpen(false)
        onDesignPicked: key => window.setDesign(key)
    }

    // While peeking: how to get back.
    Glass {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 30 * window.u
        visible: opacity > 0.01
        opacity: window.peekKept ? window.peek * (1 - window.hush) : 0
        width: peekRow.implicitWidth + 28 * window.u
        height: 36 * window.u

        Row {
            id: peekRow
            anchors.centerIn: parent
            spacing: 10 * window.u

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: window.currentEntry ? (window.currentEntry.item ? "wallhaven " + window.currentName : window.currentEntry.title || window.currentName) : ""
                font.pixelSize: 13 * window.u
                font.weight: Font.DemiBold
                color: tint.ink
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: (window.fan ? "↑↓" : "←→") + " browse  ·  Space or Esc: back to the " + window.designNames[window.design]
                font.pixelSize: 12 * window.u
                color: tint.muted
            }
        }
    }

    // ── The chosen card ──────────────────────────────────────────────────
    // The live preview as a texture, so the card in front (and a chosen
    // one) shows the video playing too.
    ShaderEffectSource {
        id: liveTexture
        width: window.width
        height: window.height
        visible: false
        sourceItem: backdrop.motionShown > 0 ? backdrop.motionItem : null
        live: true
        mipmap: true
    }

    // What a chosen card's picture is drawn from: the video that was
    // playing behind it, or the preview's image once that shows the card
    // (sharper than the card's own, which shows till then).
    readonly property var chosenArt: {
        const e = chosen;
        if (!e)
            return null;
        if (chosenLive && backdrop.motionShown > 0)
            return liveTexture;
        const f = backdrop.front;
        const src = String(f.source);
        return f.status === Image.Ready && src !== "" && (src === pictureOf(e) || src === (e.fullUrl ?? "")) ? f : null;
    }
    readonly property real chosenArtAspect: chosenArt === liveTexture || (chosenArt && stretchedOf(chosen)) ? width / Math.max(1, height)
        : chosenArt ? chosenArt.implicitWidth / Math.max(1, chosenArt.implicitHeight) : 16 / 10

    // The card out of the hand: placed where it was in the hand, then
    // moved by riseAnim, bloomAnim and backAnim.
    Item {
        id: flight

        // Each 0..1: the glow behind the card, the ring going out from it,
        // its pulse as it's set, the card gone from round its picture, the
        // picture grown into the wallpaper. And the light across the
        // picture (-0.35..1.35 as it sweeps).
        property real glow: 0
        property real ring: 0
        property real pulse: 0
        property real fade: 0
        property real bloom: 0
        property real shine: -1

        z: 20
        width: window.cardW
        height: window.cardH
        visible: window.choosing && window.design === "deck"
        opacity: window.shown

        RectangularShadow {
            anchors.fill: chosenCard
            radius: chosenCard.radius
            blur: (34 + 22 * flight.pulse) * window.u
            spread: 5 * window.u * flight.pulse
            color: Colors.withAlpha(chosenCard.dress.accent, 0.6)
            visible: opacity > 0.01
            opacity: flight.glow
        }

        // Goes out from the card as it's set.
        Rectangle {
            readonly property real grow: 64 * window.u * flight.ring

            anchors.centerIn: parent
            width: parent.width + grow * 2
            height: parent.height + grow * 2
            radius: chosenCard.radius + grow
            antialiasing: true
            color: "transparent"
            border.width: Math.max(1, 2.4 * window.u * (1 - 0.6 * flight.ring))
            border.color: chosenCard.dress.accent
            visible: opacity > 0.01
            opacity: flight.ring > 0 && flight.ring < 1 ? Math.pow(1 - flight.ring, 1.3) : 0
        }

        SwatchCard {
            id: chosenCard

            readonly property var chosen: window.chosen

            anchors.fill: parent
            scale: 1 + 0.035 * flight.pulse
            opacity: 1 - flight.fade
            u: window.u
            entry: chosen
            picture: window.pictureOf(chosen)
            front: 1
            scheme: window.schemeOf(chosen)
            imageColors: chosen && chosen.item ? chosen.colors : []
            bare: !!chosen && !!chosen.workshop
            current: window.chosenSet
            favourite: window.localFiles && !!chosen && WallpaperFavorites.favorites.indexOf(chosen.fileName) >= 0
            saved: window.remote(chosen) && window.isSaved(chosen)
            download: window.remote(chosen) && window.fetcherOf(chosen).downloadingWallpaperId === chosen.fileName ? window.fetcherOf(chosen).downloadProgress : -1
            title: window.titleOf(chosen)
            meta: window.metaOf(chosen)
            art: window.chosenArt
            artAspect: window.chosenArtAspect
            shine: flight.shine
        }

        // The picture, from its place on the card (upright by then) to the
        // whole screen: the wallpaper.
        Loader {
            active: flight.bloom > 0 && !!window.chosenArt
            sourceComponent: CardPicture {
                readonly property rect from: chosenCard.pictureRect
                readonly property real k: Math.max(0.01, flight.scale)
                // The screen, in the card's own units.
                readonly property real toX: flight.width / 2 - (flight.x + flight.width / 2) / k
                readonly property real toY: flight.height / 2 - (flight.y + flight.height / 2) / k
                readonly property real e: flight.bloom

                x: from.x + (toX - from.x) * e
                y: from.y + (toY - from.y) * e
                width: from.width + (window.width / k - from.width) * e
                height: from.height + (window.height / k - from.height) * e
                radius: chosenCard.thumbRadius * (1 - e)
                pixelScale: k
                source: window.chosenArt
                sourceAspect: window.chosenArtAspect
            }
        }
    }

    // A Wallhaven result in the middle while it downloads, or (above the
    // action row) one the picker waits for before it goes.
    Glass {
        id: waitPill

        // The entry downloading: the chosen one, or the one waited for.
        readonly property var entry: window.awaiting ? window.chosen : window.leaving
        // Kept as it fades out (entry is null by then).
        property bool wasLeaving: false

        Connections {
            target: window

            function onLeavingChanged() {
                if (window.leaving)
                    waitPill.wasLeaving = true;
            }
            function onAwaitingChanged() {
                if (window.awaiting)
                    waitPill.wasLeaving = false;
            }
        }

        z: 21
        x: wasLeaving ? (window.fan ? actions.x : Math.round((parent.width - width) / 2)) : Math.round((parent.width - width) / 2)
        y: wasLeaving ? actions.y - height - 12 * window.u
            : window.fan ? window.height - height - 48 * window.u
            : window.carousel ? window.ringCY + window.ringCardH * 0.72 + 24 * window.u
            : flight.y + flight.height / 2 + flight.height * flight.scale / 2 + 28 * window.u
        visible: opacity > 0.01
        opacity: window.awaiting || !!window.leaving ? window.shown : 0
        width: waitRow.implicitWidth + 28 * window.u
        height: 36 * window.u

        Behavior on opacity {
            NumberAnimation { duration: 220 }
        }

        Row {
            id: waitRow
            anchors.centerIn: parent
            spacing: 10 * window.u

            Spinner {
                anchors.verticalCenter: parent.verticalCenter
                width: 14 * window.u
                arcColor: tint.accent
                running: window.awaiting || !!window.leaving
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: !!waitPill.entry && !!waitPill.entry.workshop && WorkshopWallpapers.subscribing ? "Subscribing on Steam…"
                    : "Downloading " + Math.round(window.fetcherOf(waitPill.entry).downloadProgress * 100) + "%"
                    + (waitPill.wasLeaving ? " — set as the picker closes" : "")
                font.pixelSize: 13 * window.u
                font.weight: Font.DemiBold
                color: tint.ink
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: waitPill.wasLeaving ? "Esc: stop waiting"
                    : "Esc: back to the " + window.designNames[window.design]
                font.pixelSize: 12 * window.u
                color: tint.muted
            }
        }
    }

    // Nothing under a chosen card takes the pointer.
    MouseArea {
        z: 30
        anchors.fill: parent
        visible: window.choosing
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true
    }
}

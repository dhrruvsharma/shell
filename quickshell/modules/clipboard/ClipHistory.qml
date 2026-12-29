import QtQuick
import Quickshell
import Quickshell.Io

// What's been copied, newest first, as cliphist keeps it: the list, the
// pictures in it decoded into files as they're needed, and copying an entry
// again.
Scope {
    id: root

    // { clipId, isImage, preview, and for a picture: ext, w, h, size, file }
    property var entries: []
    // The list's been read (it may be empty).
    property bool ready: false

    // Pictures decoded so far, by id: their files. They're kept between
    // openings, and serve as what's dragged out too.
    property var pictures: ({})
    readonly property string dir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/qs-clip-drag"

    function load() {
        lister.running = true;
    }

    // `cliphist list`: "<id>\t<the first 100 characters>", or for a picture
    // "<id>\t[[ binary data 278 KiB png 841x466 ]]".
    function _parse(line) {
        const tab = line.indexOf("\t");
        if (tab === -1)
            return null;
        const clipId = line.substring(0, tab).trim();
        const preview = line.substring(tab + 1).replace(/\s+/g, " ").trim();
        if (!/^\d+$/.test(clipId))
            return null;
        if (!preview.startsWith("[[ binary data") && !preview.startsWith("[[ img"))
            return { clipId: clipId, isImage: false, preview: preview };
        const kind = preview.match(/\b(png|jpe?g|gif|webp|bmp|svg|tiff)\b/);
        const dims = preview.match(/\b(\d+)x(\d+)\b/);
        const size = preview.match(/\b([\d.]+ [KMG]?i?B)\b/);
        const ext = kind ? kind[1].replace("jpeg", "jpg") : "png";
        const w = dims ? Number(dims[1]) : 0;
        const h = dims ? Number(dims[2]) : 0;
        return {
            clipId: clipId,
            isImage: true,
            preview: "Image",
            ext: ext,
            w: w,
            h: h,
            size: size ? size[1] : "",
            // Its size is in the name: ids start again from 1 with a new
            // history, and an old file mustn't pass for another picture.
            file: root.dir + "/clip-" + clipId + "-" + w + "x" + h + "." + ext
        };
    }

    Process {
        id: lister
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            id: listed
        }
        onExited: {
            root.entries = listed.text.split("\n").map(root._parse).filter(e => e !== null);
            root.ready = true;
        }
    }

    // ── Pictures ─────────────────────────────────────────────────────────────

    property var _wanted: []
    property var _asked: ({})

    // `entry`'s file, once it's there (see `pictures`). Those asked for
    // together are decoded one after another: cliphist locks its database.
    function wantPicture(entry) {
        if (!entry?.isImage || root._asked[entry.clipId])
            return;
        root._asked[entry.clipId] = true;
        root._wanted.push(entry);
        Qt.callLater(root._decode);
    }

    function _decode() {
        if (decoder.running || root._wanted.length === 0)
            return;
        const args = [];
        for (const e of root._wanted.splice(0, 6))
            args.push(e.clipId, e.file);
        // Files an hour old go: a drop target may read one well after the
        // drop (an upload, say).
        decoder.command = ["bash", "-c", `
            mkdir -p "$1" && find "$1" -type f -mmin +60 -delete; shift
            while [ $# -gt 1 ]; do
                [ -s "$2" ] || { printf '%s\\t\\n' "$1" | cliphist decode > "$2.part" && mv "$2.part" "$2"; }
                [ -s "$2" ] && echo "$1 $2"
                shift 2
            done`, "clip", root.dir, ...args];
        decoder.running = true;
    }

    Process {
        id: decoder
        stdout: SplitParser {
            onRead: line => {
                const at = line.indexOf(" ");
                const next = Object.assign({}, root.pictures);
                next[line.substring(0, at)] = line.substring(at + 1);
                root.pictures = next;
            }
        }
        onExited: root._decode()
    }

    // ── Copying ──────────────────────────────────────────────────────────────
    // Detached: the clipboard is unloaded once it's rolled up, which would
    // end a copy still running.

    function copy(entry) {
        Quickshell.execDetached(["bash", "-c", `printf '%s\\t\\n' "$1" | cliphist decode | wl-copy`, "clip", entry.clipId]);
    }

    function copyText(text) {
        Quickshell.execDetached(["wl-copy", "--", text]);
    }

    // ── Dragging out ─────────────────────────────────────────────────────────
    // Pressing an entry decodes it in full (the list only holds the start of
    // it): a picture into its file, offered as text/uri-list (a terminal
    // types the path, browsers and chat apps take the file), text as
    // text/plain. The drag starts once that's ready, so a quick flick waits.

    property string dragId: ""
    property var dragMime: ({})
    readonly property bool dragReady: Object.keys(root.dragMime).length > 0

    function prepareDrag(entry) {
        if (entry.clipId === root.dragId && (root.dragReady || dragged.running))
            return;
        root.dragId = entry.clipId;
        root.dragMime = {};
        if (!entry.isImage)
            root._decodeText();
        else if (root.pictures[entry.clipId])
            root._offerPicture();
        else
            root.wantPicture(entry);
    }

    function _decodeText() {
        if (dragged.running)
            return;
        dragged.clipId = root.dragId;
        dragged.command = ["bash", "-c", `printf '%s\\t\\n' "$1" | cliphist decode`, "clip", root.dragId];
        dragged.running = true;
    }

    function _offerPicture() {
        const f = root.pictures[root.dragId];
        if (f && !root.dragReady)
            root.dragMime = { "text/uri-list": "file://" + f + "\r\n" };
    }
    onPicturesChanged: root._offerPicture()

    Process {
        id: dragged
        property string clipId: ""
        stdout: StdioCollector {
            id: draggedText
        }
        onExited: code => {
            const t = draggedText.text;
            // Another was pressed while this one was being decoded.
            if (dragged.clipId !== root.dragId) {
                if (root.entries.some(e => e.clipId === root.dragId && !e.isImage))
                    root._decodeText();
            } else if (code === 0 && t !== "") {
                root.dragMime = { "text/plain": t, "text/plain;charset=utf-8": t };
            }
        }
    }

    // ── Wiping ───────────────────────────────────────────────────────────────

    function wipe() {
        wiper.running = true;
    }

    Process {
        id: wiper
        command: ["bash", "-c", `cliphist wipe && rm -f "$1"/clip-*`, "clip", root.dir]
        onExited: {
            root.pictures = {};
            root._asked = {};
            root._wanted = [];
            root.load();
        }
    }
}

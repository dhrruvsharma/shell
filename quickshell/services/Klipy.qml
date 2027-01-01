pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// GIFs from KLIPY (klipy.com), for the clipboard's GIF section: what's
// trending, or what a search finds, a page at a time.
//
// It takes a key of your own (partner.klipy.com), kept out of the dotfiles in
// ~/.local/share/klipy/config.json (mode 600). Nothing's sent without one, or
// before load() asks.
//
// KLIPY's rules (docs.klipy.com/integration-requirements): its pictures are
// loaded from the addresses it gives, as given, and never saved; its results
// are shown in its order, apart from anyone else's. So a GIF is copied as its
// link.
Singleton {
    id: root

    readonly property string base: "https://api.klipy.com/api/v1/"
    readonly property string dataDir: Quickshell.env("HOME") + "/.local/share/klipy"
    readonly property string configPath: root.dataDir + "/config.json"

    // { apiKey, contentFilter: off | low | medium | high }
    property var config: ({})
    readonly property string apiKey: String(root.config.apiKey ?? "").trim()
    readonly property string contentFilter: root.config.contentFilter ?? "medium"
    // The file's been read, or isn't there.
    property bool ready: false
    // KLIPY turned the key down.
    property bool refused: false

    // What's been found for `query` ("" for what's trending):
    // { slug, title, preview, link, w, h }
    property var items: []
    property string query: ""
    // What `items` are for, while `query`'s are still to come.
    property string shownFor: ""
    property bool more: false
    property bool loading: false
    property string error: ""

    property int _page: 0
    property double _at: 0
    property var _request: null
    // Found again within this, it isn't asked for again (a key being tried
    // out has 100 requests an hour).
    readonly property int _fresh: 10 * 60 * 1000

    function load(query) {
        const q = query.trim();
        if (root.apiKey === "" || root.refused)
            return;
        if (q === root.query && root.error === "" && (root.loading || root._page > 0 && Date.now() - root._at < root._fresh))
            return;
        root.query = q;
        root._ask(1);
    }

    function loadMore() {
        if (root.more && !root.loading && root.error === "")
            root._ask(root._page + 1);
    }

    function setKey(key) {
        root._drop();
        root.items = [];
        root._page = 0;
        root.more = false;
        root.error = "";
        // In this order: the old key mustn't be tried again in between.
        root.config = Object.assign({}, root.config, { apiKey: key.trim() });
        root.refused = false;
        // Handed over in the environment: arguments can be read by anyone.
        writer.exec({
            command: ["sh", "-c", 'umask 077; mkdir -p "$1" && printf "%s\\n" "$KLIPY_CONFIG" > "$2.tmp" && mv -f "$2.tmp" "$2"', "sh", root.dataDir, root.configPath],
            environment: { KLIPY_CONFIG: JSON.stringify(root.config, null, 2) }
        });
    }

    Process {
        id: writer
        onExited: code => {
            if (code !== 0)
                console.warn("klipy: couldn't write", root.configPath);
        }
    }

    FileView {
        path: root.configPath
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let next = {};
            try {
                next = JSON.parse(text()) ?? {};
            } catch (e) {
                console.warn("klipy: can't read", root.configPath);
            }
            if (next.apiKey !== root.config.apiKey)
                root.refused = false;
            root.config = next;
            root.ready = true;
        }
        onLoadFailed: root.ready = true
    }

    function _drop() {
        const r = root._request;
        root._request = null;
        root.loading = false;
        r?.abort();
    }

    function _ask(page) {
        root._drop();
        root.loading = true;
        root.error = "";
        const q = root.query;
        const xhr = new XMLHttpRequest();
        root._request = xhr;
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE || root._request !== xhr)
                return;
            root._request = null;
            root.loading = false;
            root._answered(page, xhr.status, xhr.responseText);
        };
        const args = ["page=" + page, "per_page=40", "content_filter=" + encodeURIComponent(root.contentFilter)];
        if (q !== "")
            args.push("q=" + encodeURIComponent(q));
        xhr.open("GET", root.base + encodeURIComponent(root.apiKey) + "/gifs/" + (q === "" ? "trending" : "search") + "?" + args.join("&"));
        xhr.send();
        patience.restart();
    }

    Timer {
        id: patience
        interval: 15000
        onTriggered: if (root.loading) {
            root._drop();
            root._failed("KLIPY isn't answering");
        }
    }

    function _failed(why) {
        root.error = why;
        // What's there stays, if this was only for more of it.
        if (root._page === 0 || root.shownFor !== root.query) {
            root.items = [];
            root.more = false;
        }
    }

    function _answered(page, status, body) {
        let said = null;
        try {
            said = JSON.parse(body);
        } catch (e) {
        }
        if (status !== 200 || !said?.result) {
            const why = [].concat(said?.errors?.message ?? []).join(" ");
            // (A bad key is a 404.)
            if (status === 401 || /api key/i.test(why)) {
                root.refused = true;
                root._failed("KLIPY didn't accept that key");
            } else if (status === 429) {
                root._failed("KLIPY's hourly limit is used up");
            } else {
                root._failed(status === 0 ? "Can't reach KLIPY" : "KLIPY had a problem (" + status + ")");
            }
            return;
        }
        const found = (said.data?.data ?? []).map(root._entry).filter(e => e !== null);
        root.items = page === 1 ? found : root.items.concat(found);
        root.more = said.data?.has_next === true && found.length > 0;
        root._page = page;
        root.shownFor = root.query;
        root._at = Date.now();
    }

    // The first there is of `sizes` and `kinds`.
    function _pick(file, sizes, kinds) {
        for (const s of sizes)
            for (const k of kinds)
                if (file?.[s]?.[k]?.url)
                    return file[s][k];
        return null;
    }

    function _entry(raw) {
        const small = root._pick(raw.file, ["sm", "xs", "md", "hd"], ["webp", "gif"]);
        const whole = root._pick(raw.file, ["md", "hd", "sm"], ["gif", "webp"]);
        if (!small || !whole)
            return null;
        return {
            slug: String(raw.slug ?? raw.id ?? ""),
            title: String(raw.title ?? ""),
            preview: small.url,
            link: whole.url,
            w: Number(small.width) || 220,
            h: Number(small.height) || 220
        };
    }
}

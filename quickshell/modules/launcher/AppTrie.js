// The trie behind the launcher's tree (LauncherTrie.qml).
//
// Every app is filed under several keys, its roots: its whole name, each
// later word of it ("code" for Visual Studio Code), its command ("nvim"),
// what it is ("web browser", "browser") and a few of its keywords. A query
// walks the tree a letter at a time from the root; what's below where it
// stands is drawn as branches, with single-child chains folded into one
// branch ("refox" after "fi"), so most apps are a few letters away. An app
// is drawn once, under its best root there (its name before a word, before
// its command, before what it is, before a keyword).
//
// view() shows the branches folded up as buds and opens the heaviest (the
// most used) first while there are fewer than `budget` rows; place() lays
// them out a fixed distance apart, and when they're more than the screen
// holds, scrolls them like the launcher's wheel: the chosen row level with
// the trunk, the rest running off the top and bottom.
.pragma library

const VIA_RANK = { name: 0, word: 1, exec: 2, generic: 3, keyword: 4 };
// Commands that run the app rather than being it.
const WRAPPERS = ["env", "sh", "bash", "zsh", "fish", "python", "python3", "java", "uwsm", "uwsm-app", "app2unit", "gtk-launch", "dbus-launch", "prime-run", "gamemoderun", "steam-run", "electron"];

// A query or key as the tree spells it: lower case, any run of spaces and
// punctuation a single space. A space typed at the end stays (it's a step
// into the next word).
function norm(s) {
    return String(s ?? "").toLowerCase().replace(/[\s\-_.,:;()\[\]\/+·'"!?&@#|*~]+/g, " ").replace(/^ +/, "");
}

function keyOf(s) {
    return norm(s).trim();
}

// The keys `app` is filed under, best first: [{ key, via }].
function keysFor(app) {
    const out = [];
    const seen = {};
    const add = (k, via) => {
        k = keyOf(k);
        if (k.length < 2 || seen[k])
            return;
        seen[k] = true;
        out.push({ key: k, via: via });
    };
    const name = keyOf(app.name);
    add(name, "name");
    const words = name.split(" ");
    for (let i = 1; i < words.length; i++)
        if (words[i].length >= 2)
            add(words.slice(i).join(" "), "word");

    const cmd = app.command || [];
    let exe = "";
    if (cmd.length > 0 && /(^|\/)flatpak$/.test(cmd[0])) {
        const id = cmd.filter(w => /^[a-z0-9_-]+(\.[a-z0-9_-]+){2,}$/i.test(w)).pop() || "";
        exe = id.split(".").pop();
    } else {
        for (const w of cmd) {
            if (w.includes("=") || w.startsWith("-"))
                continue;
            const b = w.replace(/^.*\//, "").replace(/\.(sh|py|appimage)$/i, "");
            if (WRAPPERS.includes(b.toLowerCase()))
                continue;
            exe = b;
            break;
        }
    }
    add(exe, "exec");

    if (app.genericName) {
        add(app.genericName, "generic");
        const g = keyOf(app.genericName).split(" ");
        if (g.length > 1)
            add(g[g.length - 1], "generic");
    }
    for (const k of (app.keywords || []).slice(0, 5))
        add(k, "keyword");
    return out;
}

function _node(ch, parent) {
    return {
        ch: ch,
        parent: parent,
        path: parent ? parent.path + ch : "",
        kids: {},
        order: [],
        ends: []
    };
}

// The tree of `apps`; `weightOf(app)` says how much each one weighs (1 for
// one never used).
function build(apps, weightOf) {
    const root = _node("", null);
    const byId = {};
    const weight = {};
    for (const app of apps) {
        byId[app.id] = app;
        weight[app.id] = weightOf(app);
        for (const k of keysFor(app)) {
            let n = root;
            for (const c of k.key) {
                let m = n.kids[c];
                if (!m) {
                    m = _node(c, n);
                    n.kids[c] = m;
                }
                n = m;
            }
            n.ends.push({ id: app.id, via: k.via, key: k.key });
        }
    }
    const stack = [root];
    while (stack.length > 0) {
        const n = stack.pop();
        n.order = Object.keys(n.kids).sort().map(c => n.kids[c]);
        for (const m of n.order)
            stack.push(m);
    }
    return { root: root, byId: byId, weight: weight };
}

// How far `query` goes down the tree: { node, typed (the query as the tree
// spells it), matched (how many of its letters are on the tree) }.
function walk(trie, query) {
    const q = norm(query);
    let n = trie.root;
    let i = 0;
    for (; i < q.length; i++) {
        const m = n.kids[q[i]];
        if (!m)
            break;
        n = m;
    }
    return { node: n, typed: q, matched: i };
}

// Back from `node` to the fork above it (or the root): where ← climbs to.
function forkAbove(node) {
    let n = node.parent;
    while (n && n.parent && n.order.length < 2 && n.ends.length === 0)
        n = n.parent;
    return n ?? node;
}

// What's drawn below `start`, in at most `budget` rows:
// { top: [display node], best (the heaviest app's id), total (its weight
// sum) }. A display node is { kind: "leaf"|"bud"|"inner", key (stable
// across queries: "L<app id>" for an app, "N<path>" for a branch), path
// (the letters from the root to it), label (the letters on its branch),
// ids (its apps, heaviest first), w (their weight), children (inner) }.
function view(trie, start, budget) {
    const weight = trie.weight;

    // Each app's best root below `start`. What an app is counts from the
    // second letter typed, its keywords from the third (before that they'd
    // only crowd the first branches).
    const typed = start.path.length;
    const homes = {};
    const stack = [start];
    while (stack.length > 0) {
        const n = stack.pop();
        for (const e of n.ends) {
            if (e.via === "generic" && typed < 2 || e.via === "keyword" && typed < 3)
                continue;
            const r = VIA_RANK[e.via];
            const h = homes[e.id];
            if (!h || r < h.r || r === h.r && e.key.length < h.key.length)
                homes[e.id] = { r: r, key: e.key, node: n };
        }
        for (const m of n.order)
            stack.push(m);
    }

    // The apps (by their best roots) under each node, and where each root
    // ends.
    const eff = new Map();
    const homeAt = new Map();
    let total = 0;
    let best = "";
    for (const id in homes) {
        const h = homes[id];
        const w = weight[id] ?? 1;
        total += w;
        if (!best || _better(id, w, h, best, weight[best] ?? 1, homes[best], trie))
            best = id;
        if (!homeAt.has(h.node))
            homeAt.set(h.node, []);
        homeAt.get(h.node).push(id);
        let n = h.node;
        for (;;) {
            let e = eff.get(n);
            if (!e) {
                e = { ids: [], w: 0 };
                eff.set(n, e);
            }
            e.ids.push(id);
            e.w += w;
            if (n === start || !n.parent)
                break;
            n = n.parent;
        }
    }
    const heavy = (a, b) => (weight[b] ?? 1) - (weight[a] ?? 1) || trie.byId[a].name.localeCompare(trie.byId[b].name);
    eff.forEach(e => e.ids.sort(heavy));

    const effKids = n => n.order.filter(m => eff.has(m));

    function leaf(id, parentPath) {
        const h = homes[id];
        return { kind: "leaf", key: "L" + id, path: h.key, label: h.key.slice(parentPath.length), ids: [id], w: weight[id] ?? 1 };
    }

    // The display nodes below char node `c` (whose path is `path`).
    function below(c, path) {
        const out = [];
        for (const id of (homeAt.get(c) ?? []).slice().sort(heavy))
            out.push(leaf(id, path));
        for (const m of effKids(c)) {
            const e = eff.get(m);
            if (e.ids.length === 1) {
                out.push(leaf(e.ids[0], path));
                continue;
            }
            let n = m;
            let label = m.ch;
            for (;;) {
                const ks = effKids(n);
                if (homeAt.has(n) || ks.length !== 1)
                    break;
                n = ks[0];
                label += n.ch;
            }
            const en = eff.get(n);
            out.push({ kind: "bud", key: "N" + n.path, path: n.path, label: label, ids: en.ids, w: en.w, node: n });
        }
        return out;
    }

    const top = below(start, start.path);
    let rows = top.length;
    // Open the heaviest buds while their branches fit.
    const buds = top.filter(d => d.kind === "bud");
    while (buds.length > 0) {
        buds.sort((a, b) => b.w - a.w);
        let opened = false;
        for (let i = 0; i < buds.length; i++) {
            const b = buds[i];
            const kids = below(b.node, b.path);
            if (rows - 1 + kids.length > budget)
                continue;
            b.kind = "inner";
            b.children = kids;
            rows += kids.length - 1;
            buds.splice(i, 1);
            for (const k of kids)
                if (k.kind === "bud")
                    buds.push(k);
            opened = true;
            break;
        }
        if (!opened)
            break;
    }
    return { top: top, best: best, total: total, rows: rows };
}

// The app to offer first: the most used; among equals the one whose name
// (rather than a word of it, its command…) was typed, then the shortest.
function _better(a, wa, ha, b, wb, hb, trie) {
    if (wa !== wb)
        return wa > wb;
    if (ha.r !== hb.r)
        return ha.r < hb.r;
    if (ha.key.length !== hb.key.length)
        return ha.key.length < hb.key.length;
    return trie.byId[a].name.localeCompare(trie.byId[b].name) < 0;
}

// Where everything goes: `top` from view() hung off the point (x, y) in
// rows `rowH` apart (the row whose key is `sel` `selH`), branch levels
// `colW` apart, every row's end lined up in one column. Returns the nodes,
// parents first: { key, kind, path, label, ids, w, depth, x, y, px, py,
// parentKey, lit (on the way to `sel`), sel }, and the rows' keys in
// order. Rows taller in all than `p.room` are scrolled to put `sel` at y.
function place(top, p) {
    const nodes = [];
    const rows = [];
    let maxDepth = 0;
    let rowsH = 0;
    const scan = (list, depth) => {
        for (const d of list) {
            d.depth = depth;
            if (d.kind === "inner") {
                maxDepth = Math.max(maxDepth, depth);
                scan(d.children, depth + 1);
            } else {
                rowsH += d.key === p.sel ? p.selH : p.rowH;
            }
        }
    };
    scan(top, 1);

    const endX = p.x + (maxDepth + 1) * p.colW;
    let y = p.y - rowsH / 2;
    const lay = (list, parent) => {
        let first = null;
        let last = null;
        let lit = false;
        for (const d of list) {
            const node = {
                key: d.key,
                kind: d.kind,
                path: d.path,
                label: d.label,
                ids: d.ids,
                w: d.w,
                depth: d.depth,
                parentKey: parent ? parent.key : "",
                sel: d.kind !== "inner" && d.key === p.sel,
                lit: false,
                x: 0,
                y: 0,
                px: 0,
                py: 0
            };
            nodes.push(node);
            if (d.kind === "inner") {
                const r = lay(d.children, node);
                node.x = p.x + d.depth * p.colW;
                node.y = (r.first + r.last) / 2;
                node.lit = r.lit;
            } else {
                const h = node.sel ? p.selH : p.rowH;
                node.x = endX;
                node.y = y + (node.sel ? p.rowH / 2 : h / 2);
                y += h;
                node.lit = node.sel;
                rows.push(d.key);
            }
            if (first === null)
                first = node.y;
            last = node.y;
            lit = lit || node.lit;
        }
        return { first: first, last: last, lit: lit };
    };
    lay(top, null);

    // Too many to fit: the chosen row level with the trunk.
    if (rowsH > p.room) {
        const s = nodes.find(n => n.sel);
        if (s) {
            const dy = p.y - s.y;
            for (const n of nodes)
                n.y += dy;
        }
    }

    const at = {};
    for (const n of nodes)
        at[n.key] = n;
    for (const n of nodes) {
        const parent = at[n.parentKey];
        n.px = parent ? parent.x : p.x;
        n.py = parent ? parent.y : p.y;
    }
    return { nodes: nodes, rows: rows, endX: endX };
}

// The branch from (x0, y0) to (x1, y1) as an SVG path, in the theme's
// hand: a growing stem (organic), a circuit trace with chamfered elbows
// (circuit), a family tree's brackets (chart), a constellation's line
// (constellation).
function branch(style, x0, y0, x1, y1) {
    const f = v => Math.round(v * 10) / 10;
    const dx = x1 - x0;
    const dy = y1 - y0;
    if (style === "constellation" || Math.abs(dy) < 0.5)
        return "M " + f(x0) + " " + f(y0) + " L " + f(x1) + " " + f(y1);
    if (style === "chart") {
        const xm = x0 + Math.min(28, dx * 0.4);
        return "M " + f(x0) + " " + f(y0) + " H " + f(xm) + " V " + f(y1) + " H " + f(x1);
    }
    if (style === "circuit") {
        const xm = x0 + Math.min(34, dx * 0.4);
        const c = Math.min(10, Math.abs(dy) / 2, dx / 5);
        const s = Math.sign(dy);
        return "M " + f(x0) + " " + f(y0) + " H " + f(xm - c) + " L " + f(xm) + " " + f(y0 + s * c) + " V " + f(y1 - s * c) + " L " + f(xm + c) + " " + f(y1) + " H " + f(x1);
    }
    const k = Math.min(dx * 0.55, 120);
    return "M " + f(x0) + " " + f(y0) + " C " + f(x0 + k) + " " + f(y0) + " " + f(x1 - k) + " " + f(y1) + " " + f(x1) + " " + f(y1);
}

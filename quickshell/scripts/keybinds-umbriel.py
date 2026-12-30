#!/usr/bin/env python3
"""Read and edit Umbriel's binds, for the keybinds manager
(services/Keybinds.qml): the same commands and answers as keybinds.py has for
Hyprland's.

  keybinds-umbriel.py list                every bind as JSON
  keybinds-umbriel.py apply '<json>'      add, edit and delete binds
  keybinds-umbriel.py restore '<json>'    put backups back: undo

They are the [keybinds] entries of ~/.config/umbriel/config.toml and of the
files it includes. The last one for a key has it (a file's includes come
before the file itself), so those that lose out aren't listed.

An edit rewrites just the key or the value that changed and keeps the rest of
the line as written. The comment at the end of a bind's line is its label, the
one above a group of binds their heading.

Every change is tried before it is written: a scratch copy of the config has
to give `umbriel config validate` nothing new to say, and the new bind has to
be the one its key gets. The old file is backed up as keybinds.py does, then
overwritten in place, and Umbriel, watching it, reloads it.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import tomllib
from pathlib import Path
from types import SimpleNamespace

sys.dont_write_bytecode = True
import keybinds as hypr  # what a command does, headings, backups, writing

CONFIG_DIR = Path(os.environ.get("QS_KEYBINDS_UMBRIEL_DIR")
                  or Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "umbriel")
MAIN = "config.toml"


# ── TOML source scanning ────────────────────────────────────────────────────
# tomllib reads the values; this finds where they are written. It only ever
# sees text tomllib has taken.

def skip_string(t, i):
    """Just past the string opening at i."""
    q = t[i]
    escapes = q == '"'
    if t.startswith(q * 3, i):
        i += 3
        while not t.startswith(q * 3, i):
            i += 2 if escapes and t[i] == "\\" else 1
        i += 3
        while t[i:i + 1] == q:  # quotes right before the closing three
            i += 1
        return i
    i += 1
    while t[i] != q:
        i += 2 if escapes and t[i] == "\\" else 1
    return i + 1


def skip_value(t, i, stops="#\n"):
    """Just past the value at i."""
    if t[i] in "\"'":
        return skip_string(t, i)
    depth, end = 0, i
    while i < len(t):
        c = t[i]
        if depth == 0 and c in stops:
            break
        if c in "\"'":
            i = end = skip_string(t, i)
            continue
        if c == "#":  # in an array over several lines
            i = line_end(t, i)
            continue
        i += 1
        if c in "[{":
            depth += 1
        elif c in "]}":
            depth -= 1
            if depth == 0:
                return i
        if not c.isspace():
            end = i
    return end


def read_key(t, i):
    """The parts of the dotted key at i, and where it stops (at its = or ])."""
    parts = []
    while True:
        while t[i] in " \t":
            i += 1
        j = i
        if t[i] in "\"'":
            j = skip_string(t, i)
            parts.append(tomllib.loads("k = " + t[i:j])["k"])
        else:
            while t[j] not in " \t.=]":
                j += 1
            parts.append(t[i:j])
        while t[j] in " \t":
            j += 1
        if t[j] != ".":
            return parts, j
        i = j + 1


def line_end(t, i):
    end = t.find("\n", i)
    return len(t) if end < 0 else end


class Source:
    """A config file and the entries of its [keybinds] table: each with its
    key as written, its value, and where they are."""

    def __init__(self, name, text):
        self.name = name
        self.text = text
        try:
            self.data = tomllib.loads(text)
        except tomllib.TOMLDecodeError as e:
            raise ValueError(f"{name} isn't valid TOML: {e}") from None
        self.entries = []
        self.table_end = None  # after the last thing in [keybinds]
        self._scan()

    def _scan(self):
        t, i, table = self.text, 0, []
        while i < len(t):
            if t[i].isspace():
                i += 1
            elif t[i] == "#":
                i = line_end(t, i)
            elif t[i] == "[":
                start = i
                table, i = read_key(t, i + (2 if t.startswith("[[", i) else 1))
                i = line_end(t, i)
                if table == ["keybinds"]:
                    self.table_end = i
                elif len(table) == 2 and table[0] == "keybinds":  # a bind in a table of its own
                    self._entry(start, i, i, table, None)
            else:
                start = i
                key, i = read_key(t, i)
                v0 = i + 1
                while t[v0] in " \t":
                    v0 += 1
                i = v1 = skip_value(t, v0)
                if table == ["keybinds"]:
                    self.table_end = line_end(t, v1)
                if table + key[:-1] == ["keybinds"]:
                    self._entry(start, v0, v1, table + key, key)

    def _entry(self, start, v0, v1, path, key):
        """key: how it's written in [keybinds], where the panel can change it;
        None for a table."""
        t = self.text
        rest = t[v1:line_end(t, v1)]
        comment = v1 + rest.index("#") if rest.lstrip().startswith("#") else None
        self.entries.append({
            "chord": path[1], "start": start, "keyEnd": len(t[:t.rindex("=", start, v0)].rstrip()) if key else v0,
            "v0": v0, "v1": v1, "comment": comment, "end": line_end(t, v1),
            "line": t.count("\n", 0, start) + 1, "endLine": t.count("\n", 0, v1) + 1,
            "raw": t[start:v1], "value": self.data["keybinds"][path[1]], "plain": key is not None and len(key) == 1,
        })

    def label(self, e):
        return "" if e["comment"] is None else self.text[e["comment"]:e["end"]].lstrip("#").strip()

    def sections(self):
        """The heading each entry is under, by keybinds.py's rules for Lua."""
        lua = re.sub(r"^([ \t]*)#", r"\1--", self.text, flags=re.M)
        return hypr.assign_sections(SimpleNamespace(name=self.name, text=lua, calls=self.entries, string_locals=dict))


def table_entries(raw):
    """An inline table's entries as [key, raw value]."""
    entries, i = [], 1
    while True:
        while raw[i] in " \t\n,":
            i += 1
        if raw[i] == "}":
            return entries
        key, i = read_key(raw, i)
        i += 1
        while raw[i] in " \t":
            i += 1
        j = skip_value(raw, i, ",}")
        entries.append([".".join(key), raw[i:j]])
        i = j


def toml_string(s):
    """A TOML literal for s: as it is where that's possible, so a command's
    own quotes stay readable."""
    if '"' in s or "\\" in s:
        if not re.search(r"[\x00-\x08\x0a-\x1f\x7f]", s):
            if "'" not in s:
                return "'" + s + "'"
            if "'''" not in s and not s.endswith("'"):
                return "'''" + s + "'''"
    return json.dumps(s, ensure_ascii=False)


# ── The files, as Umbriel puts them together ────────────────────────────────

def name_of(path, folder):
    """What a file is called here: its name if it's right in the folder."""
    return path.name if path.parent == folder else str(path)


def load_sources(folder):
    """The config's files in the order Umbriel applies them."""
    found, seen = [], set()

    def visit(path, optional=False):
        real = path.resolve()
        if real in seen or not path.is_file():
            return
        seen.add(real)
        src = Source(name_of(path, folder), path.read_text(encoding="utf-8"))
        include = src.data.get("include")
        include = include if isinstance(include, dict) else {}
        more = include.get("optional")
        for files in (include.get("files"), more.get("files") if isinstance(more, dict) else None):
            for f in files if isinstance(files, list) else []:
                visit(Path(os.path.normpath(path.parent / os.path.expandvars(os.path.expanduser(str(f))))))
        found.append(src)

    visit(folder / MAIN)
    return found


# ── Keys ────────────────────────────────────────────────────────────────────

MODS = {"shift": "SHIFT", "ctrl": "CTRL", "control": "CTRL", "alt": "ALT", "super": "SUPER", "logo": "SUPER",
        "win": "SUPER"}
WORDS = {"SUPER": "Super", "CTRL": "Ctrl", "ALT": "Alt", "SHIFT": "Shift"}
ALONE = {"SUPER": "Super_L", "CTRL": "Control_L", "ALT": "Alt_L", "SHIFT": "Shift_L"}
# Umbriel's names for the mouse, and the panel's (Hyprland's).
POINTER = {"MouseLeft": "mouse:272", "MouseRight": "mouse:273", "MouseMiddle": "mouse:274", "MouseBack": "mouse:275",
           "MouseForward": "mouse:276", "WheelUp": "mouse_up", "WheelDown": "mouse_down", "WheelLeft": "mouse_left",
           "WheelRight": "mouse_right"}
FROM_POINTER = {v: k for k, v in POINTER.items()}
KEY_ALIASES = {"page_up": "prior", "page_down": "next"}
KEY_NAMES = {"prior": "Page_Up", "next": "Page_Down", "bracketleft": "BracketLeft", "bracketright": "BracketRight"}


def norm(key):
    return KEY_ALIASES.get(key.lower(), key.lower())


def parse_chord(text, mod):
    """(submap, mods, key) as the panel names them, or None for one Umbriel
    can't read either. mod: the modifier `Mod` stands for."""
    submap = ""
    m = re.match(r"submap\[([^\]]+)\],?(.+)$", text)
    if m:
        submap, text = m.groups()
    *held, key = text.split("+")
    mods = [mod if h.lower() == "mod" else MODS.get(h.lower()) for h in held]
    if not key or None in mods:
        return None
    alone = mod if key.lower() == "mod" else MODS.get(key.lower())
    if alone:
        return None if mods else (submap, [], ALONE[alone])
    key = next((v for k, v in POINTER.items() if k.lower() == key.lower()), key)
    return submap, hypr.mod_sort(mods), key


def chord_text(op, mod, old=None):
    """The key of a bind with the op's mods and key. old: the one it takes
    the place of, whose submap and word for Super it keeps."""
    mods, key = hypr.check_combo(op)
    if key.lower().startswith("code:"):
        raise ValueError("Umbriel binds keys by name, and this one has none here")
    if key in FROM_POINTER and not mods:
        raise ValueError("Umbriel wants a modifier held with the mouse")
    bad = [m for m in mods if m not in WORDS]
    if bad:
        raise ValueError(f"Umbriel has no {bad[0]} modifier")
    prefix = re.match(r"submap\[[^\]]+\],?", old or "")
    spelled = next((h for h in re.split(r"[+,]", old or "") if MODS.get(h.lower()) == mod), "Mod")
    words = [spelled if m == mod else WORDS[m] for m in hypr.mod_sort(mods)]
    name = FROM_POINTER.get(key) or KEY_NAMES.get(norm(key)) or key[:1].upper() + key[1:]
    return (prefix.group(0) if prefix else "") + "+".join(words + [name])


def is_keyboard(key):
    return key not in FROM_POINTER and key not in ALONE.values()


# ── What a bind does ────────────────────────────────────────────────────────

GROUPS = {"Apps": ("app", "rocket_launch"), "Focus": ("window", "select_window"), "Move & size": ("window", "open_with"),
          "Windows": ("window", "web_asset"), "Scratchpad": ("workspace", "layers"),
          "Workspaces": ("workspace", "space_dashboard"), "Overview": ("shell", "view_quilt"),
          "Screencasting": ("system", "screen_share"), "System": ("system", "settings")}

# action: title, category, glyph, the editor's preset
PLAIN = {
    "window-close": ("Close window", "window", "close", "close"),
    "window-kill": ("Kill window", "window", "dangerous", "kill"),
    "window-toggle-floating": ("Toggle floating", "window", "picture_in_picture_alt", "float"),
    "window-toggle-fullscreen": ("Fullscreen", "window", "fullscreen", "fullscreen"),
    "window-toggle-maximize": ("Maximize", "window", "open_in_full", "maximize"),
    "window-toggle-pinned": ("Pin window", "window", "push_pin", "pin"),
    "window-center": ("Center window", "window", "filter_center_focus", "center"),
    "column-toggle-tabbed": ("Toggle tabs", "window", "tab", "group"),
    "overview-toggle": ("Overview", "shell", "view_quilt", "overview"),
    "session-quit": ("Quit Umbriel", "system", "logout", "exit"),
}


def action_list():
    """Every action the installed Umbriel has, from its own help:
    [{name, args, group, text}]."""
    try:
        p = subprocess.run(["umbriel", "msg", "--help"], capture_output=True, text=True, timeout=5)
    except (FileNotFoundError, subprocess.TimeoutExpired):
        return []
    actions, group = [], ""
    for line in p.stdout.splitlines():
        m = re.match(r"^  ([a-z][a-z-]*)((?: \S+)*)\s{2,}(\S.*)$", line)
        if m and group:
            actions.append({"name": m[1], "args": m[2].strip(), "group": group, "text": m[3]})
        elif line in GROUPS:
            group = line
    return actions


def describe(action, actions):
    """title, category, glyph, app, and the editor's preset and param."""
    word, _, rest = action.strip().partition(" ")
    rest = rest.strip()

    def res(title, cat, glyph, preset="action", param=action, app=""):
        return {"title": title, "category": cat, "glyph": glyph, "app": app, "preset": preset, "param": param}

    if word in ("spawn", "spawn-floating"):
        title, cat, glyph, app, preset = hypr.describe_exec(rest)
        if word == "spawn":
            return res(title, cat, glyph, preset, rest, app)
        return res(title + " (floating)", cat, glyph, app=app)
    if word in PLAIN and not rest:
        return res(*PLAIN[word], "")
    m = re.fullmatch(r"window-(focus|move)-(left|right|up|down)", word)
    if m and not rest:
        verb, way = m.groups()
        return res(f"{hypr.cap(verb)} {way}", "window", hypr.DIRECTIONS[way], verb + "dir", way)
    where = re.fullmatch(r"--index (\d+)", rest)
    if word == "workspace-switch" and where:
        return res(f"Workspace {where[1]}", "workspace", f"#{where[1]}", "focusws", where[1])
    if word == "window-move-to-workspace" and where:
        return res(f"Move to workspace {where[1]}", "workspace", "move_down", "movews", where[1])
    m = re.fullmatch(r"(workspace|window-move-to-workspace)-(next|previous)", word)
    if m and not rest:
        glyph = "arrow_right_alt" if m[2] == "next" else "keyboard_backspace"
        if m[1] == "workspace":
            return res(f"{hypr.cap(m[2])} workspace", "workspace", glyph, "focusws", m[2])
        return res(f"Move to {m[2]} workspace", "workspace", "move_down", "movews", m[2])
    name = re.fullmatch(r"(?!--)[^\s'\"\\]+", rest)
    if word in ("workspace-switch", "window-move-to-workspace") and name:
        if word == "workspace-switch":
            return res(f"Workspace {rest}", "workspace", "space_dashboard", "focusws", rest)
        return res(f"Move to workspace {rest}", "workspace", "move_down", "movews", rest)
    if word == "window-move-to-scratchpad" and name:
        return res(f"Move to scratchpad {rest}", "workspace", "move_down", "movews", f"special:{rest}")
    if word == "scratchpad-toggle" and (name or not rest):
        return res("Scratchpad" + (f" · {rest}" if rest else ""), "workspace", "layers", "special", rest)
    if word == "workspace-set-layout" and rest:
        return res(f"Layout · {rest}", "window", "view_column", "layout", rest)
    if word == "submap":
        return res("Leave submap" if rest == "reset" else f"Submap · {rest}", "system", "keyboard_command_key")
    known = next((a for a in actions if a["name"] == word), None)
    if known:
        return res(known["text"] + (f" · {rest}" if rest else ""), *GROUPS[known["group"]])
    return res(hypr.cap(action.replace("-", " ")), "custom", "code")


# ── Listing ─────────────────────────────────────────────────────────────────

EXTRAS = ("cooldown_ms", "submap")


def bind_of(src, e, section, mod, actions, folder):
    chord = parse_chord(e["chord"], mod)
    value = e["value"] if isinstance(e["value"], dict) else {"action": e["value"]}
    main, late = value.get("action"), value.get("release")
    if chord is None or not isinstance(main or late, str):
        return None  # Umbriel ignores it too
    submap, mods, key = chord
    does = describe(main or late, actions)
    if main and late:
        does.update(title=f"{does['title']}, then {describe(late, actions)['title']}", preset="action", param=main)
    on = {"locked": value.get("allow_when_locked") is True, "dont_inhibit": value.get("allow_when_inhibited") is True,
          "release": not main,
          "repeating": bool(main) and is_keyboard(key) and "submap" not in value and value.get("repeat") is not False}
    label = src.label(e)
    written = e["raw"][e["v0"] - e["start"]:]
    others = [f"{k} = {v}" for k, v in (table_entries(written) if written[:1] == "{" else []) if k != ("action" if main else "release")]
    return {
        "id": f"{src.name}:{e['line']}", "file": src.name, "line": e["line"], "endLine": e["endLine"],
        "keys": e["chord"], "mods": mods, "key": key, "modmask": sum(hypr.MOD_BITS[m] for m in mods), "submap": submap,
        "opts": {**{k: True for k, v in on.items() if v}, **{k: value[k] for k in EXTRAS if k in value}},
        "description": label, "raw": e["raw"],
        "rawArgs": {"keys": src.text[e["start"]:e["keyEnd"]], "dsp": main or late, "opts": ", ".join(others)},
        "editable": e["plain"] and (folder / src.name).parent == folder, "generated": False, "groupSize": 1, "groupIndex": 0,
        "section": f"Submap · {submap}" if submap else section, **does, **({"title": label} if label else {}),
    }


def collect(folder, actions=()):
    """The config's files, and the binds Umbriel gets from them in the order
    they're written."""
    sources = load_sources(folder)
    mod = "SUPER"
    merged = {}  # Umbriel's one [keybinds] table: later files take a key over
    for src in sources:
        general = src.data.get("general")
        if isinstance(general, dict) and isinstance(general.get("mod_key"), str):
            mod = MODS.get(general["mod_key"].lower(), mod)
        for e, section in zip(src.entries, src.sections()):
            merged[e["chord"]] = (src, e, section)

    # Two spellings of a key: of the same words the last one in the table has
    # it, else the first; the table is in the order of its keys.
    taken = {}
    for text in sorted(merged):
        src, e, section = merged[text]
        b = bind_of(src, e, section, mod, actions, folder)
        if b is None:
            continue
        combo = (b["submap"], tuple(b["mods"]), norm(b["key"]))
        spelled = sorted(MODS.get(w.lower(), "Mod") for w in re.split(r"[+,]", text)[:-1])
        if combo not in taken or taken[combo][0] == spelled:
            taken[combo] = (spelled, b)
    order = {src.name: i for i, src in enumerate(sorted(sources, key=lambda s: (s.name != MAIN, s.name)))}
    binds = sorted((b for _, b in taken.values()), key=lambda b: (order[b["file"]], b["line"]))
    return sources, binds, mod


def file_info(sources, binds, folder):
    files = []
    for src in sources:
        if (folder / src.name).parent != folder or not (src.entries or src.name == MAIN):
            continue
        sections = {}
        for b in binds:
            if b["file"] == src.name and not b["submap"]:
                s = sections.setdefault(b["section"], {"title": b["section"], "count": 0, "anchorLine": 0, "anchorRaw": ""})
                s["count"] += 1
                if b["editable"]:
                    s["anchorLine"], s["anchorRaw"] = b["line"], b["raw"]
        files.append({"name": src.name, "path": str(folder / src.name), "mainMod": None,
                      "sections": [s for s in sections.values() if s["anchorLine"]]})
    return sorted(files, key=lambda f: (f["name"] != MAIN, f["name"]))


def diagnostics(folder):
    """What Umbriel says about the config: [(severity, message)]."""
    try:
        p = subprocess.run(["umbriel", "config", "validate", "-c", str(folder / MAIN), "--json"],
                           capture_output=True, text=True, timeout=10)
        return [(d["severity"], d["message"]) for d in json.loads(p.stdout)["diagnostics"]]
    except (FileNotFoundError, subprocess.TimeoutExpired, ValueError, KeyError):
        return []


def list_binds():
    answer = {"ok": False, "dir": str(CONFIG_DIR), "binds": [], "files": []}
    if not (CONFIG_DIR / MAIN).exists():
        return {**answer, "error": "no-config"}
    actions = action_list()
    try:
        sources, binds, mod = collect(CONFIG_DIR, actions)
    except ValueError as e:
        return {**answer, "error": str(e)}
    errors = [message for severity, message in diagnostics(CONFIG_DIR) if severity == "error"]
    # (Umbriel doesn't say which binds it has, so nothing's known to be live.)
    return {**answer, "ok": True, "probeError": errors[0] if errors else "", "files": file_info(sources, binds, CONFIG_DIR),
            "binds": binds, "mod": mod, "actions": actions, "live": [], "liveOk": False, "configErrors": ""}


# ── Writing ─────────────────────────────────────────────────────────────────

def value_text(old, action, flags, keyboard):
    """A bind's value with what changed put in. old: the value as written, or
    None for a new bind; action, flags: None to keep them."""
    entries = [["action", old]] if old and old[0] != "{" else table_entries(old) if old else []
    keys = [k for k, _ in entries]

    def put(key, raw):
        entry = next((e for e in entries if e[0] == key), None)
        if entry and raw is None:
            entries.remove(entry)
        elif entry:
            entry[1] = raw
        elif raw is not None:
            entries.append([key, raw])

    slot = "release" if "release" in keys and "action" not in keys else "action"
    if flags is not None:
        late = "release" if flags.get("release") else "action"
        if entries and late != slot:
            if late in keys:
                raise ValueError("this bind already does something else when it's let go; change it in the file")
            next(e for e in entries if e[0] == slot)[0] = late
        slot = late
        put("repeat", "false" if keyboard and slot == "action" and not flags.get("repeating") else None)
        put("allow_when_locked", "true" if flags.get("locked") else None)
        put("allow_when_inhibited", "true" if flags.get("dont_inhibit") else None)
    if action is not None:
        entry = next((e for e in entries if e[0] == slot), None)
        if entry:
            entry[1] = toml_string(action)
        else:
            entries.insert(0, [slot, toml_string(action)])
    if len(entries) == 1 and entries[0][0] == "action":
        return entries[0][1]
    return "{ " + ", ".join(f"{k} = {v}" for k, v in entries) + " }"


def find_entry(src, line, raw):
    """The entry that read as `raw` at `line`, wherever it is by now."""
    same = [e for e in src.entries if e["raw"] == raw]
    e = next((e for e in same if e["line"] == line), same[0] if len(same) == 1 else None)
    if e is None:
        raise ValueError(f"{src.name} changed since it was read; reopen the keybinds panel")
    return e


def delete_piece(src, e):
    """What goes with a deleted entry: its lines, and the comment heading them
    if nothing is left under it."""
    t = src.text
    lines = t.split("\n")
    first, last = e["line"] - 1, e["endLine"] - 1
    top = first
    while top > 0 and lines[top - 1].lstrip().startswith("#"):
        top -= 1
    block = lines[top:first]
    below = lines[last + 1].strip() if last + 1 < len(lines) else ""
    goes = block and (re.match(r"\s*#+\s*(NOTE|TODO|FIXME|XXX|HACK)\b", block[0], re.I) or not below or below[0] in "#[")
    a = sum(len(x) + 1 for x in lines[:top if goes else first])
    b = min(e["end"] + 1, len(t))
    # Don't leave two blank lines where it was.
    if (a == 0 or t[:a].endswith("\n\n")) and t[b:b + 1] == "\n":
        b += 1
    return a, b, ""


def apply_op(name, text, op, mod):
    """(new text, line of the bind made or kept, or None) for one change."""
    src = Source(name, text)
    action = op.get("dispatcher")
    if action is not None:
        action = action.strip()
        if not action:
            raise ValueError("the action is empty")
    label = op.get("description")
    if label is not None:
        label = " ".join(label.split())
    kind = op.get("op")

    if kind == "delete":
        return hypr.apply_pieces(text, [delete_piece(src, find_entry(src, op.get("line"), op.get("raw", "")))]), None

    if kind == "edit":
        e = find_entry(src, op.get("line"), op.get("raw", ""))
        _, _, key = parse_chord(e["chord"], mod)
        pieces = []
        if op.get("keysChanged"):
            key = op.get("key", "")
            pieces.append((e["start"], e["keyEnd"], json.dumps(chord_text(op, mod, e["chord"]))))
        if action is not None or op.get("flags") is not None:
            old = text[e["v0"]:e["v1"]]
            pieces.append((e["v0"], e["v1"], value_text(old, action, op.get("flags"), is_keyboard(key))))
        if label is not None:
            pieces.append((e["v1"], e["end"], f"  # {label}" if label else ""))
        return hypr.apply_pieces(text, pieces), e["line"]

    if kind == "add":
        if action is None:
            raise ValueError("the action is empty")
        line = (json.dumps(chord_text(op, mod)) + " = " + value_text(None, action, op.get("flags") or {}, is_keyboard(op["key"]))
                + (f"  # {label}" if label else ""))
        anchor = find_entry(src, op.get("anchorLine"), op["anchorRaw"]) if op.get("anchorRaw") else None
        if anchor:
            pos = anchor["end"]
            line = re.match(r"[ \t]*", text[text.rfind("\n", 0, anchor["start"]) + 1:])[0] + line
        elif src.table_end is not None:
            pos = src.table_end
        else:
            pos = len(text.rstrip())
            line = ("\n" if pos else "") + "[keybinds]\n" + line
        new = text[:pos] + ("\n" if pos else "") + line + (text[pos:] or "\n")
        return new, new.count("\n", 0, pos + (1 if pos else 0) + len(line)) + 1
    raise ValueError(f"unknown change “{kind}”")


def trouble(ops, texts, lines, mod):
    """What's wrong with the changed files, tried on a scratch copy of the
    config, or None."""
    with tempfile.TemporaryDirectory(prefix="qs-keybinds-") as tmp:
        trial = Path(tmp).resolve() / "umbriel"
        shutil.copytree(CONFIG_DIR, trial, ignore_dangling_symlinks=True)
        before = diagnostics(trial)
        for name, text in texts.items():
            (trial / name).write_text(text, encoding="utf-8")
        _, binds, _ = collect(trial)
        for message in (m for m in diagnostics(trial) if m not in before):
            why = re.fullmatch(r"ignoring keybind '.*' \((.*)\)", message[1])
            return "Umbriel wouldn't take that: " + (why[1] if why else message[1])
        for n, (name, line) in lines.items():
            op = ops[n]
            b = next((b for b in binds if b["file"] == name and b["line"] == line), None)
            if b is None:
                return f"another bind for that key wins over the one in {name}; replace it, or save this one in {MAIN}"
            if op.get("op") == "add" or op.get("keysChanged"):
                mods, key = hypr.check_combo(op)
                if (b["mods"], norm(b["key"])) != (hypr.mod_sort(mods), norm(key)):
                    return "the new bind didn't read back as written; nothing was saved"
    return None


def apply(payload):
    """The changes as keybinds.py takes them, with an action as Umbriel writes
    it for the dispatcher."""
    ops = payload.get("ops") or []
    if not ops:
        return {"ok": False, "error": "nothing to change"}
    try:
        sources, _, mod = collect(CONFIG_DIR)
        originals = {s.name: s.text for s in sources if (CONFIG_DIR / s.name).parent == CONFIG_DIR}
        # Deletions first: a key can't be in a table twice, not even on the way
        # to one bind taking another's place.
        texts, lines = hypr.make_changes(ops, originals, lambda name, text, op: apply_op(name, text, op, mod), CONFIG_DIR,
                                         lambda op: (op.get("op") != "delete", *hypr.bottom_up(op)))
        error = trouble(ops, texts, lines, mod)
    except ValueError as e:
        error = str(e)
    if error:
        return {"ok": False, "error": error}
    return hypr.save(CONFIG_DIR, originals, texts, lines)


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    try:
        if cmd == "list":
            hypr.out(list_binds())
        elif cmd in ("apply", "restore"):
            payload = json.loads(sys.argv[2] if len(sys.argv) > 2 else sys.stdin.read())
            hypr.out(apply(payload) if cmd == "apply" else hypr.restore(payload, CONFIG_DIR))
        else:
            hypr.out({"ok": False, "error": f"unknown command {cmd}"})
    except Exception as e:  # the panel always gets an answer
        hypr.out({"ok": False, "error": f"{type(e).__name__}: {e}"})


if __name__ == "__main__":
    main()

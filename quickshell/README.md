# QuickShell Config

A feature-complete [Quickshell](https://quickshell.outfoxxed.me/) desktop shell for **Arch Linux + Hyprland, niri or Umbriel**, written entirely in QML. Covers everything from a top bar and control center to an AI chat panel, anime/manga/novel readers, and a Wallhaven wallpaper browser — all within a single shell process.

---

## Table of Contents

1. [Installation](#installation)
2. [Architecture](#architecture)
3. [Customizer](#customizer)
4. [Bar](#bar)
5. [Edge Line & Minimal Mode](#edge-line--minimal-mode)
6. [Control Center](#control-center)
7. [Panels & Overlays](#panels--overlays)
   - [Launcher](#launcher)
   - [Window Switcher](#window-switcher)
   - [Panorama](#panorama)
   - [Network Panel](#network-panel)
   - [Media Panel & CAVA](#media-panel--cava)
   - [Calendar](#calendar)
   - [OSD](#osd)
   - [Keybinds Manager](#keybinds-manager)
   - [Screenshots](#screenshots)
   - [Screen recording](#screen-recording)
   - [Screen sharing](#screen-sharing)
8. [Notes Drawer](#notes-drawer)
9. [Clipboard Manager](#clipboard-manager)
10. [Power Menu](#power-menu)
11. [GitHub Contributions](#github-contributions)
12. [Wallpaper](#wallpaper)
    - [Swatch Deck Picker](#swatch-deck-picker)
    - [Wallhaven Browser](#wallhaven-browser)
13. [Media Features](#media-features)
    - [Anime](#anime)
    - [Manga](#manga)
    - [Novel](#novel)
    - [Spotify Lyrics](#spotify-lyrics)
14. [AI Chat](#ai-chat)
    - [Aikira (Character Chat)](#aikira-character-chat)
    - [Ollama Chat](#ollama-chat)
15. [Theming & Colors](#theming--colors)
16. [Settings](#settings)
17. [IPC Reference](#ipc-reference)
18. [Hardcoded Paths](#hardcoded-paths)
19. [Standalone Packages](#standalone-packages)

---

## Installation

Targets **Arch Linux** with **Hyprland (0.56+, Lua config)**, **niri (26.04+)** or **Umbriel (1.1+)**; see [Hyprland, niri and Umbriel](#hyprland-niri-and-umbriel) for what differs. The repo holds the whole dotfiles tree; the shell lives in `quickshell/`, and the installer also reads `hypr/quickshell.lua`, `niri/quickshell.kdl` and `umbriel/quickshell.toml` next to it.

```bash
git clone https://github.com/dhrruvsharma/shell.git ~/dotfiles
cd ~/dotfiles/quickshell
./install.sh
```

The installer:

1. Installs the packages with `pacman` (Quickshell, Qt6 extras, PipeWire, NetworkManager, BlueZ + `python-gobject` for the pairing agent, `cava`, `cliphist`, `grim`/`slurp`, `matugen`, Nerd Fonts, Noto incl. CJK, …); no AUR helper is needed
2. Fetches the Material Symbols icon font (unless it's already installed) and the Google Fonts used by the Art Deco, Gothic, Newspaper, Wasteland, Observatory, Abyss, Devaloka, Siege, Sekiro and Grimoire themes (and the brush faces of the Cave Abode and Wabi-sabi power menus) into `~/.local/share/fonts/quickshell-themes`
3. Symlinks the config to `~/.config/quickshell` (an existing one is backed up to `quickshell.bak-<timestamp>`)
4. Creates the data directories (`~/Pictures/wallpapers`, `~/Pictures/Screenshots`, `~/Videos/recordings`, …), links `setwall` into `~/.local/bin`, and registers the matugen template; creates your settings files from `defaults/` (see [Your settings](#your-settings)), and any missing compositor config or matugen colour file in `~/.config` from `../dotfiles-defaults/` (a `hyprland.lua` only if you have no `hyprland.conf`)
5. Copies `hypr/quickshell.lua` (keybinds, blur, animations, scale) into `~/.config/hypr` and adds `require("quickshell")` to your `hyprland.lua` — after asking. For niri it copies `niri/quickshell.kdl` (keybinds, the wallpaper's colours) and includes it at the end of your `config.kdl`; for Umbriel, `umbriel/quickshell.toml` (the same, with a shader for the focused window's border), added to the `[include]` of your `config.toml`
6. Generates the notes drawer's IPC command list and asks for a GitHub username for the contributions widget

Run it as your normal user, not root; it calls `sudo` itself.

| Flag | Effect |
|---|---|
| `--copy` | Copy the config instead of symlinking it |
| `--no-deps` | Skip package and font installation |
| `--extras` | Also install `ollama`, `github-cli` and `go` (for the Spotify lyrics), and create the Python venvs for Anime/Manga/Novel |
| `--no-hypr`, `--no-niri`, `--no-umbriel` | Leave `~/.config/hypr`, `~/.config/niri` or `~/.config/umbriel` untouched |
| `--compositor C` | `hyprland`, `niri` or `umbriel`, several with commas, or `all`: which to install and set up (otherwise those already installed, or Hyprland) |
| `--github USER` | GitHub user for the contributions widget (blank disables it) |
| `-y`, `--yes` | Don't prompt for confirmation |
| `--update` | Pull the latest changes and redo the setup they need (see [Updating](#updating)) |

### Hyprland, niri and Umbriel

One shell runs on all three. `services/Compositor.qml` tells which it's on and gives the rest of the shell its workspaces, windows and screens (niri's and Umbriel's come from their sockets, `services/Niri.qml` and `services/Umbriel.qml`). What a compositor can't do is left out there:

| | Hyprland | niri | Umbriel |
|---|---|---|---|
| Workspaces (disc, edge line) | Any number, made by going to them | Those on the focused screen, with niri's empty last one | Those on the focused screen, with Umbriel's empty last one |
| Hovering a workspace on the disc | Live window pictures | Its columns, with the apps' icons | Its columns, with still window pictures |
| ALT + TAB | The panorama or the window grid | niri's overview | Umbriel's overview |
| Switching workspaces through the panorama | Yes | No | Yes, as a shader of Umbriel's own switch |
| The Customizer's *Windows* chapter | Yes | No: niri takes its options only from its config | Yes, but for opacity, the corners' shape and the shadows' fall-off |
| Desktop themes | Shell, wallpaper layer, widgets, lock screen, window borders and corners, screen effect | The same without the windows and the screen effect | As on Hyprland |
| Keybinds manager | Yes | niri's own hotkey list | Yes |
| Screen-share picker | The shell's, through Hyprland's portal | The GNOME portal's | The shell's, through Umbriel's portal |
| Night light | `hyprsunset` | `gammastep` | `gammastep` |
| Border colours from the wallpaper | `hypr/colors.lua` | `niri/colors.kdl` | `umbriel/colors.toml` |

### Updating

When the repo gets new commits, update from the folder you installed from:

```bash
cd ~/dotfiles/quickshell
./install.sh --update
```

This:

1. Fetches and fast-forwards your checkout to its upstream branch, listing the new commits
2. Runs the **new** `install.sh` to catch up on whatever the update needs: new packages and fonts, missing state files from `defaults/`, the `setwall` link and matugen template, the IPC command list, and `hypr/quickshell.lua`, `niri/quickshell.kdl` or `umbriel/quickshell.toml` when it changed (after asking, with your old copy backed up as `….bak-<timestamp>`)

`--no-deps`, `--no-hypr`, `--extras` and `--yes` work as they do for installing, e.g. `./install.sh --update --no-deps` to skip `pacman`. Quickshell reloads its config by itself when files change; if anything looks off afterwards, restart it with `qs kill; qs -d`.

#### Your settings

What you change in the shell is saved to files inside the config folder, which git ignores, so updates never touch them:

| File | Holds |
|---|---|
| `barlayout.conf` | Bar edge and widget order |
| `barsettings.json` | Bar widgets shown or hidden, its form (pills, one strip, floating or framed, and the frame's thickness), container colours, transparency, outline and widths |
| `desktoptheme.json` | Desktop theme and screen effect |
| `desktopwidgets.json` | Desktop widgets and their positions |
| `lockscreen.json` | Lock screen themes |
| `cavawidget.json` | Cava visualizer widget |
| `config/workspacedisc.json` | Workspace disc corner, look and hiding |
| `opening.json` | Hover or click for the edges and the bar's panels |
| `edgeline.json` | Edge line: its border and place, tabs and how each is arranged, minimal mode |
| `dns.json` | Names given to your own DNS servers (the servers themselves are set on the connection, in NetworkManager) |
| `edgecommands.json` | The IPC commands pinned to the edge line's commands tile |
| `screenrecord.json` | Whether screen recordings take the system's sound |
| `windowlook.json` | Window settings set in the Customizer |
| `palette.json` | Colour scheme: light or dark, kind, contrast |
| `colors/Colors.json` | Colour scheme (written by matugen via `setwall`) |
| `calendar_notes.conf`, `notepad.conf`, `notes.conf`, `pet.json` | Calendar notes, notepad, notes drawer, bar pet |
| `ipc-commands.json` | Generated by the installer |

A new install starts from the copies in `defaults/`: the installer creates any of these files that's missing from there, so deleting one resets that setting on the next `./install.sh --update`.

The same goes for the files outside `quickshell/` that each install owns. They're created once from `dotfiles-defaults/` in the repo and never updated afterwards:

| File | Holds |
|---|---|
| `hypr/hyprland.lua`, `niri/config.kdl`, `umbriel/config.toml` | Your compositor's config (the repo's copies are only starting points) |
| `hypr/xdph.conf`, `xdg-desktop-portal-umbriel/config.toml` | The screen-share portal's, which name the shell's [picker](#screen-sharing) |
| `hypr/colors.lua`, `hypr/colors.conf`, `niri/colors.kdl`, `umbriel/colors.toml`, `kitty/colors.conf`, `rofi/colors.rasi`, `cava/config` | Colours written by matugen on every wallpaper change |

#### If you've changed code

Edits to files the update doesn't touch are left as they are. If you've edited a file the update also changes, the update stops before changing anything and lists the files. Commit or stash them, update, then bring your edits back:

```bash
git stash
./install.sh --update
git stash pop      # may need resolving if your edits clash with the update
```

If your branch has commits of its own, the update won't merge them for you: `git pull --rebase` (or merge) yourself, then run `./install.sh --update` to catch up on setup.

#### `--copy` installs

The checkout is updated as above, and then the copy in `~/.config/quickshell` is brought up to date file by file. Files you've changed in the copy are kept, and the new version is put next to them as `<file>.new` for you to compare.

#### Updating an older install

Older checkouts still track the settings files, `hyprland.lua` and the matugen colour files, so a plain `git pull` (or an older `--update`) stops on them, or deletes your `hyprland.lua`. Get the new installer first, then update:

```bash
cd ~/dotfiles/quickshell
git fetch
git checkout '@{u}' -- install.sh
./install.sh --update
```

Your settings carry over: the files you'd changed, `hyprland.lua` and your colours included, are kept as they are, and the ones you hadn't are recreated from `defaults/` and `dotfiles-defaults/`.

### After installing

1. Autostart the shell and clipboard history from your Hyprland config:
   ```lua
   hl.on("hyprland.start", function()
       hl.exec_cmd("wl-paste --watch cliphist store")
       hl.exec_cmd("qs")
   end)
   ```
   Then log into Hyprland, or run `hyprctl reload`. In niri's `config.kdl`:
   ```kdl
   spawn-sh-at-startup "wl-paste --watch cliphist store"
   spawn-sh-at-startup "exec ~/.config/quickshell/scripts/qs-nothp qs"
   ```
   In Umbriel's `config.toml`:
   ```toml
   [general]
   autostart = ["wl-paste --watch cliphist store", "exec ~/.config/quickshell/scripts/qs-nothp qs"]
   ```
2. Put a wallpaper in `~/Pictures/wallpapers` and run `setwall <file>` — it sets the wallpaper and generates the colour scheme with matugen.
3. Panels are sized for monitor scale `1`; the installer warns if a monitor uses another scale.
4. Change the GitHub widget's user later with `qs ipc call github setUser <name>` (an empty string disables it).
5. Anime, Manga, Novel, Aikira and Spotify Lyrics need their backends set up — see [Media Features](#media-features) and [AI Chat](#ai-chat), or run the installer with `--extras` for the venvs and Go.

---

## Architecture

Every feature is a QML `Loader` inside a single `ShellRoot` (`shell.qml`). Components start with `active: false` and are instantiated only on first use — a 600 ms deactivation timer fully unloads them after closing, keeping memory footprint low while the shell itself is always running.

Backend data (anime, manga, novel, AI chat) is split into two layers:

| Layer | Location | Role |
|---|---|---|
| Python backend | `scripts/` | Scrapes / proxies data, exposes a local HTTP API |
| QML service + module | `services/` + `modules/` | Consumes the API, stores state, renders UI |

Services that own a Python process launch it on startup; no separate daemon management is required unless you prefer a persistent server independent of Quickshell.

---

## Customizer

`modules/customizer/` — **SUPER + I** (or `qs ipc call customizer toggle`). Everything that can be set, bound as a book in the desktop theme's own manner: Sekiro's black lacquer with red-edged pages, Cathedral's vellum Book of Hours, Broadsheet's style book on newsprint, a man page for Mainframe, a palm-leaf shastra for Devaloka… It opens on its cover, which swings over as the book comes to the middle of the screen. Each spread pairs a **plate** on the left, a live figure of what's being set (the real bar, the real workspace disc, your windows tiled with your gaps, the themes on a shelf…) that lights whatever the pointer is on opposite, with the **settings** on the right; pages are numbered in Roman numerals at their foot.

Turn pages at their lower corners, by the thumb-index tabs on the book's edges (chapters you've passed stand out on the left, those ahead on the right), from the contents, or with ← → / PgUp PgDn, 1–9 for a chapter and Home for the contents; the ribbon brings you back to the contents and Esc closes the book. A jump of several pages riffles through them.

| Chapter | What it sets |
|---|---|
| I. How Things Open | Which launcher (the wheel, the trie or the card catalogue); hover or click for the launcher (left edge), the notes drawer (bottom edge), GitHub/timer (right edge) and the bar widgets' panels (calendar, system, network, media, updates); how long a widget waits under the pointer; whether something opened on hover closes again once the pointer leaves it (a click inside keeps it), and after how long |
| II. The Bar | What it shows and the edge it lies on; its form (pills, one strip, floating or framed), colours, transparency and outline; each widget's width and what text that doesn't fit does (the bar settings, formerly their own panel) |
| III. The Workspace Disc | Always there, or hidden once you've stayed on one workspace a while and back as you switch or reach into its corner, opened out while switching if you like; its corner, look, size, peek, chambers and the cog's teeth |
| IV. Windows | The compositor's gaps, border, corner radius and shape, layout, opacity, dimming, blur, shadows and animations, set over the desktop theme's and your config's (an undo mark gives each back) |
| V. Theme & Colour | The desktop theme (take a book down from the shelf), its screen effect and whether the lock screen follows; the colour scheme matugen makes: light or dark, its kind (tonal spot, content, vibrant, fruit salad…, each shown as swatches from your wallpaper) and contrast |
| VI. The Desktop | Desktop widgets and the visualizer, and whether a chosen wallpaper grows in |
| VII. Notices | Do not disturb, how long a toast stays, the night light and its warmth |
| VIII. The Companion | The bar pet: shown, kind, coat, name, how much it talks, where it roams, whether it sleeps at night |
| IX. The Edge Line | Whether it's there, minimal mode, its border (or click along one on the plate), length, its glance on hover and how it folds up; its tabs: which panels go together in each (carried between them on the page), their names, glyphs and order, and the panels left out, with the popout drawn on the plate as it lays a tab out |

Window settings are applied (with `hyprctl eval`, or over Umbriel's socket) after the desktop theme's own overrides, so they survive theme changes and reloads (`windowlook.json`); the colour scheme is read by `scripts/wallpaper-apply` for every new wallpaper (`palette.json`).

**IPC:** `qs ipc call customizer toggle`, `open <chapter>` (`opening`, `bar`, `disc`, `gaps`, `glass`, `theme`, `palette`, `desktop`, `notices`, `pet`, a chapter's number, `""` for where it was left), `close`; `qs ipc call windowLook set <option> <value>` (`general.gaps_in 8`, `decoration.blur.enabled false`…), `reset <option>`, `resetAll`, `get <option>`

---

## Bar

`modules/bar/` — a 42 px strip on any edge of the screen: `Bar.qml` holds its surface and the room it reserves, `TopBar.qml` the widgets.

**Start:** CPU · Battery · Clock · Bluetooth  
**Middle:** Media pill (track info + controls, shown when something is playing)  
**End:** Updates · Network · Volume · Temperature · Memory · Settings · System Tray

- **Widgets:** drag one onto another to group them, or into a gap to move it. `qs ipc call barLayout reset` restores the default order.
- **Form** (`services/StripShape.qml`, `components/StripBand.qml`, `StripDrawer.qml`, `StripDivider.qml`; the frame: `modules/bar/BarFrame.qml`, `components/FramePiece.qml`): *Pills* puts each widget in a container of its own over the wallpaper, a group of them in a tray. *One strip* makes the bar and the panels that hang from it one surface. The strip is a band of the containers' colour flush to its edge; at its ends it turns down into the screen's sides. The system, media and updates panels, the calendar and a tray app's right-click menu are drawers of it: the same colour, unfolding out of its inner edge through fillets, and the theme's hairline runs along the strip, down each fillet and round the drawer without a break. A drawer that would come out too near either end of the bar (the calendar under a clock at the left, the updates panel and tray menus at the right) sits in that corner instead, joined to the screen's side as well. The fillets and corners are the desktop theme's: curves for the round themes, cuts for HUD, Neon Noir and Sekiro, steps for Art Deco, square for Mainframe, Broadsheet and Siege; along the straight stretches run Broadsheet's rules, Observatory's graduation, Devaloka's temple border, Abyss's light, Siege's battlements or Grimoire's thorns, and Wasteland bolts the ends. The widgets lie flat on it: each icon in the theme's accent (or the wallpaper's, whichever reads) before its value in the text's colour, washed in that colour under the pointer when they do something, a mark between islands (none inside a group). With transparency the strip fades as set and its drawers no further than readable. *Floating* is that same surface as a pill of its own: clear of the screen's edge and standing in from its sides (20 px unless set otherwise, the windows' outer gap in `hypr/hyprland.lua`; the rule under the form sets it, with a tick where your windows stand), its four corners the theme's (round, cut, stepped or square) and the hairline all the way round it. The widgets lie flat on it and the panels are drawers of it as on the strip; one that would come out too near an end of the bar sits flush with the pill's end instead, the pill's end running straight on down its side. *Framed* is the strip with the same band carried on round the rest of the screen (10 px thick unless set otherwise; the rule under the form sets it, 2 to 42 px): its ends turn down into the frame's sides instead of the screen's, and the frame's far side turns up into them, so the desktop sits in one surface of the strip's colour and transparency with the theme's inner corners, its hairline and trim (Broadsheet's rules boxing the screen like a page, Siege's battlements all round, Observatory's graduation…) running all the way round. The frame reserves its room on those edges, so windows tile inside it, the outer gap clear of it, and so does everything that keeps clear of the bar (the edge line lives along its inner side, the GitHub popout and notes drawer come out of it). A drawer in the bar's corner lies against the frame's side and joins it through a fillet of its own, the hairline going on down the frame below it. The frame's pieces are thin surfaces of their own on the Bottom layer, under every panel, and never take the pointer, so the edge strips work through them. Chapter II, § 2 of the [Customizer](#customizer), or `qs ipc call barSettings setStyle pills|strip|floating|frame` (`toggleStyle` goes round them), `setInset <px>` and `setFrame <px>`.
- **Settings** (chapter II of the [Customizer](#customizer), `services/BarSettings.qml`): the gear on the bar or **SUPER + B** opens the book there. Show or hide any widget (the gear, media pill, tray and pet too; hidden ones keep their place), from tick boxes or by clicking them on the plate of the bar over your wallpaper. Choose its form: pills, one strip, floating or framed. Colour the containers from the wallpaper (a tone of matugen's scheme, *Default* being the usual look) or with a picker (saturation/brightness square, hue strip, hex code, swatches), and the text the same way, with a readability check. Transparency fades the containers but never the text; an outline helps them read when they're faint. Also the bar's edge and its widgets back in order. The **Widths** spread sets each container's width (Auto fits its text, a slider sets any width, *All of them* sets them all at once); text that no longer fits is cut short with "…" and scrolls through like the media pill's title, on hover, all the time or never, slow, steady or brisk. Widths apply while the bar lies along the top or bottom. Everything applies live and is saved to `barsettings.json`.
- **Panels:** the clock opens the calendar, the CPU widget the system panel, Wi-Fi and Bluetooth the network panel, the media pill the media panel and the updates count the updates panel, on a click or, if set so in the Customizer, when the pointer rests on the widget.
- **Edge:** drag an empty stretch of the bar towards another edge and let go to move it there. On the left or right edge it stands on end and each widget shows a compact upright face. Panels that hang from the bar follow it.
- **Workspace disc** (`modules/workspacedisc/`): peeks out of a screen corner beside the bar. Hover it to open it out, click a chamber to switch workspace, drag it to another corner. Set to hide when idle (Customizer, chapter III) it tucks itself away once you've stayed on one workspace for a while, and comes back as you switch or when the pointer reaches its corner.

**IPC:** `qs ipc call barLayout setEdge top|bottom|left|right`, `toggleEdge`, `edge`; `qs ipc call barSettings toggle|open|close`, `setStyle pills|strip|floating|frame`, `toggleStyle`, `style`, `setInset <px>` (the floating pill's distance in from the screen's sides), `setFrame <px>` (the frame's thickness), `toggleWidget <cpu|memory|temp|battery|clock|network|bluetooth|volume|updates|settings|media|tray|pet>`, `setColor <#rrggbb>` (`""` for the wallpaper's), `setTransparency <0-100>`, `resetLook`, `setWidth <widget> <px>` (`0` for auto), `setOverflow hover|always|cut`, `resetWidths`

---

## Edge Line & Minimal Mode

`modules/edgeline/` + `services/EdgeLine.qml` — the whole shell folded into a thin line on a border of the screen. Drag it anywhere along a border, or across to another one: it slides after the pointer and lands on the nearest. On the bar's edge it lives along the bar's inner side. Its brighter stretch is the workspace you're on, among the ones there are; it lights up once when a notification comes in, turns red when the battery runs low, and breathes red while the screen's being recorded.

- **Peek:** rest the pointer on it and it swells into a pill showing the time, the date (or what's playing), the battery while it's running on it, and how many notifications there are. At its end are the **screen tools**: a screenshot of an area, record (stop, with how long it's been, while it records) and whether the next recording has the system's sound; the pointer on one names it beside the pill. A click on a tool uses it, anywhere else on the pill opens the popout. (See [Screen recording](#screen-recording).)
- **Open:** click it and it opens into **one popout**. On the screen's bare border it comes out of the border: flush with the edge and flared into it (the bubble of `components/Popout`, whose new `alwaysBubble` and `cornerRadius` keep it a bubble in every theme, with the theme's own far corners), sliding out from under the edge. Along the bar's inner side it's a box in the desktop theme's frame instead. The line stretches along the border into its **strip** — the workspaces (click a dot, or scroll), the time, the **tabs**, and at the far end *Arrange the tabs*, the launcher, the power menu and minimal mode — and the tab that's chosen stands beside it with all of its panels open at once, laid out together like a collage: side by side, or one over another, whichever wastes least room for the panels' usual sizes and stays low along a flat border or narrow up a standing one. Worked out from their usual sizes, it keeps its shape while what they show comes and goes (a panel just grows or shrinks in its place). Another tab (a click, the wheel over the strip, Tab, or 1–9) and the popout takes that tab's shape.
- **Arranging a tab:** the strip's *Arrange* button puts a card over each panel. Carry one onto another panel's edge and it goes beside that one, on that side; onto the edge of the whole collage, and it goes beside all of them. Where it would land lights up as you carry it (red, and refused, when the popout wouldn't fit on the screen that way). The arrangement stays with the tab, in `edgeline.json`; *Automatic* gives the tab back the one worked out for it, and *Done* or Esc finishes. A panel added to an arranged tab later joins at its end; one taken out leaves it.
- **Folding up:** a moment after the pointer leaves it (not while you're typing in it), on Esc, or with a click on the strip's bare stretch. Opened from the keyboard, it waits for the pointer a while longer. Dragging the strip's bare stretch moves it and opens it again where it lands.
- **Minimal mode** (the last button on the strip, or **SUPER + SHIFT + \`**, the key under Esc): the bar, the workspace disc, the desktop widgets and the visualizer go away, windows take the bar's room, and the line does all of it. Its button brings them back.

**Tabs** are groups of panels, set in the [Customizer](#customizer), chapter IX: carry a panel to another tab, onto the dotted line for a tab of its own, or onto the shelf to leave it out (five to a tab); rename a tab, change its glyph, reorder or remove it. They start as *Overview* (workspaces, calendar, notifications), *Connect* (Wi-Fi, Bluetooth, DNS, VPN), *Listen* (media, sound), *System* (system, tray, commands) and *Notes*; a panel added later joins the tab of the one it goes with (DNS and VPN: Wi-Fi's; Commands: System's) if there's room, or gets a tab of its own, rather than waiting unseen on the shelf. The panels are fixed, and made like the [Control Center](#control-center) (the theme's type, meters and wording: Cave Abode's jade slips and flying letters, Siege's dispatches and war drums, Neon Noir's `NET // ネット`…):

| Panel | What it does |
|---|---|
| Workspaces | A card for each workspace with its windows' icons; click to go there. The focused window's title underneath |
| Calendar | The time, the day and the month; days with calendar notes are marked. Arrows page through months, the month's name brings today back |
| Media | What's playing, as in the control center; the theme's line for the quiet while nothing is |
| Wi-Fi | The radio, wired and tethered links, the networks around. A click joins a saved or open network, or asks for the password; the end button disconnects or forgets. A join that fails says why (wrong password, out of reach, no address) under the list and in a notification. *All networks* opens the network panel |
| Bluetooth | The adapter and its paired devices (connected first, with their battery); a click connects or disconnects. *Pair a device* opens the orbit map |
| VPN | WireGuard tunnels through NetworkManager (`services/Vpn.qml`): *Import* (or drop the file on the panel) takes the `.conf` your provider gives you, under its own name, without connecting it; a click connects one (one at a time) or disconnects it, with a spinner meanwhile; its end button removes one (asked first). Once up, the tunnel's own DNS server is asked something: no answer, and it says nothing comes back through it (server down, keys out of date). Couldn't connect, and why, shows under the list and in a notification. The pill shows a lock while one's up. OpenVPN and other kinds show up too once NetworkManager has their plugin (`networkmanager-openvpn`, …) |
| DNS | Who answers the lookups on the connection in use: *Automatic* (the network's own), AdGuard, Cloudflare, Quad9, Google, or a server of your own typed under them (`dns.adguard.com`, `tls://…`, `https://…/dns-query`, addresses, `address#name`). A server is tried before it's used, and lookups through it once it is (it goes back to what was there if they fail); one that can't be reached says why under the list and in a notification, and so does DNS set here that stops answering later. Each network keeps its own |
| Sound | Volume and outputs, brightness, the night light's warmth |
| System | CPU, memory, heat, disk, uptime and the battery; buttons for the control center, wallpapers, themes, the Customizer, the clipboard, keybinds, the notepad and updates |
| Notes | The notepad's notes (the ones **SUPER + N** pins on its board): write in one right there, start one, delete one |
| Notifications | The list, with each app's buttons and replies, *Clear all* and do not disturb |
| Tray | The tray's icons; a right click opens the app's menu inside the panel, submenus too |
| Commands | The shell's IPC commands you pin, a tile each: a click runs it (`qs ipc call …`, as a keybind would) and the edge line folds; what a command gives back (`barLayout edge` → `top`) or why it couldn't run shows under the tiles. *Add* lists every command the running shell takes (`qs ipc show`, plus any the installer found whose part of the shell isn't loaded just now), searchable and grouped by target; a click pins one, and one that takes arguments asks for them (checked against their types) and a name for its tile first. Carry a tile to reorder, right-click to rename it, its × unpins it. Kept in `edgecommands.json` |

**DNS** (`services/Dns.qml`, `scripts/dns-probe.py`) goes through NetworkManager, on the connection itself. While NetworkManager hands DNS to systemd-resolved, servers are used encrypted: DNS over TLS to port 853, strictly, each certificate checked against the server's name (what Android calls Private DNS). Otherwise they're plain DNS on port 53, and an address that can't exist (192.0.2.53) is asked alongside: a network that answers it answers every DNS question itself (some routers and ISPs intercept port 53), so the panel says the server can't be reached that way instead of claiming one it never reached, and checks whether encrypted DNS gets through. If it does, *Copy the setup* copies the one-time setup as root: `systemctl enable --now systemd-resolved`, `/etc/resolv.conf` linked to systemd-resolved's stub, NetworkManager restarted. Names given to your own servers are kept in `dns.json`.

Settings are kept in `edgeline.json`: where it is, its tabs, the tab it opens on, minimal mode, `peek` (the pill on hover), `closeOnLeave` and `closeDelay` (ms), `length` (px).

**Keys:** **SUPER + \`** opens or folds it, **SUPER + SHIFT + \`** toggles minimal mode.  
**IPC:** `qs ipc call edgeLine toggle|open|close`, `tab <n>` (from 1), `panel <workspaces|calendar|media|wifi|bluetooth|dns|vpn|sound|system|notes|notifications|tray|commands>` (the tab it's in), `minimal`, `setMinimal <bool>`, `place <top|bottom|left|right> <0-1>`, `enable|disable`, `reset`

---

## Control Center

`modules/control/ControlCenter.qml` — a full-height panel on the left (468 px wide), hanging clear of the bar on whichever edge it stands. It's made like the desktop theme's widgets (`ControlStyle.qml` reads `WidgetStyle`): the theme's widget frame is its surface (a scrap plate in Wasteland, a war banner in Siege, a lancet window in Cathedral, a newspaper column in Broadsheet…), with the theme's type, wording, meters and art throughout. Without a theme it's a plain rounded card.

From the top:
- **Masthead** (`Masthead.qml`) — the time in the theme's display face and the day as the theme keeps it (the watch of the siege, the canonical hour, the tithi and nakshatra, the boat's depth, the edition on the street…), and your avatar in the theme's frame (click it to pick another).
- **Switches** (`Toggles.qml`) — Wi-Fi and Bluetooth as wide tiles (the chevron opens the network panel on that tab; Bluetooth shows the connected device and its battery), then do not disturb, night light, airplane mode, the power profile (a click steps through them) and the desktop theme (opens the Themes panel).
- **Levels** (`Levels.qml`) — volume (the glyph mutes, the chevron lists the outputs by their short names), brightness, and the night light's warmth while it's on. Tracks are drawn in the theme's meter style (hazard tape, prayer beads, a sword drawn from its scabbard…). The volume/brightness OSD stays quiet while the panel is open.
- **Now playing** (`NowPlaying.qml`) — art, track, progress (click to seek) and controls, while a player is around.
- **Notifications** (`NotificationList.qml`) — newest first under the theme's name for them ("Radio chatter", "Dispatches", "Stop press"…), with a count and *Clear all*; they take whatever height is left. A click runs the app's default action; the cross dismisses one (the app is told). With none, the theme's line for the quiet.
- **Machine** (`Vitals.qml`) — CPU, memory, temperature and disk on the theme's meters, and the uptime.
- **Power** (`PowerRow.qml`) — lock, sleep (locks first, then suspends once every screen is covered), log out, restart, shut down; the last three ask for a second click.

**Do not disturb** (`services/Notification.qml`) holds back every toast but critical ones; the notifications still land in the list, and the setting is kept in `notifications.json`. **Night light** (`services/NightLight.qml`) runs `hyprsunset`, or `gammastep` on niri and Umbriel (install it with `sudo pacman -S hyprsunset` or `gammastep`); the choice and warmth are kept in `nightlight.json` and restored when the shell starts. **Airplane mode** (`services/Radios.qml`) blocks every radio with `rfkill`.

**IPC:** `qs ipc call controlCenter changeVisible` · `qs ipc call notifications toggleDnd|setDnd <bool>|clear` · `qs ipc call nightLight toggle|setTemperature <kelvin>`

---

## Panels & Overlays

### Launcher

`modules/launcher/` (`LauncherWindow.qml`, `LauncherStyleSwitch.qml`; the wheel: `LauncherDial.qml`, `DialApp.qml`, `DialFace.qml` and one `*Face.qml` per theme; `LauncherStage.qml` under the other two; the trie: `LauncherTrie.qml`, `TrieNode.qml`, `AppTrie.js`; the catalogue: `LauncherCatalogue.qml`, `CatalogueCard.qml`)

Opens with **SUPER+R**, by hovering the **left 2 px edge** of the screen (bottom 600 px), or via IPC. It comes in three forms; **Ctrl+Tab** inside steps through them (or the names at its top right, or the customizer's chapter I), and what's typed carries over. The choice is kept in `~/.config/quickshell/launcher.json`.

**The wheel.** A great wheel rolls out of the left edge with the apps riding its rim. Turning it brings an app to the pointer at three o'clock, where it swells and its name is set large beside it in the theme's display face, with what it is, whether it runs in a terminal, and its actions. The wheel's face is the desktop theme's own object, and its pointer reaches across to the name:

| Theme | Wheel | Pointer |
|---|---|---|
| none | tonal dial, minute marks | accent pill and halo |
| HUD | game selection wheel, bearings | target brackets, `▸ EQUIP` tracer |
| Mainframe | reel of nine-track tape | read head, tape threading on |
| Astral | orrery, the sun at the hub | a course plotted in dots |
| Still | dry garden raked round its stones | a dot and a hairline |
| Cave Abode | luopan: mountains, trigrams, branches | the red thread |
| Neon Noir | round neon sign, katakana | a third tube and a chevron |
| Wabi-sabi | ensō on washi, mended in gold | vermilion seal, seam of gold |
| Art Deco | elevator dial gone round, gilt rays | gilt needle |
| Cathedral | rose window in stone | gilded rod, quatrefoil |
| Broadsheet | rotary telephone dial | finger stop; the name a headline on a clipping |
| Wasteland | a valve's rusted handwheel | hazard tape |
| Observatory | astrolabe, the rete turning over the plate | its rule, and a sight |
| Abyss | sonar scope | the sweep, `CONTACT` |
| Devaloka | Konark sun wheel | a lotus and a thread of gold, temple border |
| Siege | war shield in your tincture, hands aimed at the app | a longsword laid out |
| Sekiro | iron tsuba, the season inlaid in gold | the blade from its habaki; the name over crimson |
| Grimoire | summoning circle: the star of the seven planets, their names written round the ring, candles at its points | a ritual knife; the name lit in witchfire |

- **Turning:** ↑ / ↓, Page Up / Page Down, the scroll wheel (touchpads glide), or drag the wheel round (it runs on with a flick). Click an app on the rim to turn to it, click the one at the pointer (or its name) to launch. With more apps than the rim shows it wraps round from the last to the first; the letter each run of names starts with sits on the band inside the rim.
- **Search:** just type; the best match comes to the pointer. **Tab** steps through the app's actions, **Enter** launches, **Esc** clears the search, then closes.

**The trie.** The apps' names grow out of a seed at the left edge as a tree, a letter to a branch. What you type is the trunk, a knot for each letter, and the tree fans out from its tip to the apps those letters can still lead to. Each letter walks a step down, the branches it rules out wither and droop, and what's left grows into their place; single-child chains fold into one branch (`fi` → `refox`), so most apps are two or three letters away.
- **Many roots per app:** its name, each later word of it (`code` → Visual Studio Code), its command (`nvim`), what it is (`browser`, from the second letter) and its keywords (from the third). An app shows once, under its best root.
- **Weight:** the apps you launch most are the thickest branches, and are offered first. Branches that don't fit on screen stay folded as **buds** (a count and their first icons); the heaviest open first.
- **Off the tree:** the letters past its end are a dead, dashed twig, and the nearest matches (initials, letters in order…) are grafted on in dashes.
- **Keys:** ↑ / ↓ choose a row, **Tab** or **→** goes on to the next fork along it (or right to its app), **←** climbs back a fork, **Enter** opens the app (or walks into a bud), **Shift+Tab** steps through the app's actions, **Esc** clears, then closes. Click an app to open it, a knot or bud to walk there, a typed letter to go back to it.
- Each desktop theme draws the branches its own way: grown stems (none, Still, Cave Abode, Wabi-sabi, Devaloka, Sekiro, Grimoire), circuit traces (HUD, Mainframe, Neon Noir, Art Deco), a family tree's brackets (Cathedral, Broadsheet, Wasteland, Siege) or constellation lines (Astral, Observatory, Abyss).

**The card catalogue.** A cabinet of small drawers slides in from the left, a drawer to a letter, with a first drawer (★) of the most borrowed apps. The open drawer stands pulled out beside it: the front index card read in full, the tops and staggered tabs of the cards behind it showing.
- Each card is typed like a library's: a call number (a Dewey class from the app's categories, the first letters of its name), the title, a summary, its form, subjects and shelf mark (its command), the reading room for terminal apps, *see also* for its actions, and a stamp of how often it's been borrowed.
- **Typing** looks it up: the drawer of the first letter comes out with the matching cards, best first; one found under another heading than its name (its command, a keyword) is a *see* card with a coloured tab.
- **Keys:** ↑ / ↓ (or the scroll wheel) flip, ← / → and Tab go from drawer to drawer, **Enter** (or a click on the front card) borrows the app: it's stamped and launched. **Shift+Tab** picks a *see also* action. Click a card behind to flip to it, a drawer to open it.

Both rank and launch through **`services/AppRegistry.qml`**: Quickshell's desktop-entry index (it follows installs and removals live, and parses each `Exec` line), with icons from your GTK icon theme via `scripts/app-icons.py`. Launch counts are kept in `~/.cache/quickshell/appusage.json`. Apps start detached from the shell (a reload doesn't kill them), in their working directory, and in a terminal (`$TERMINAL`, else kitty) when their entry asks for one — btop, htop, nvim, nvtop, yazi…

**IPC:** `qs ipc call launcherWindow toggle` · `qs ipc call launcherWindow style dial|trie|catalogue` · `qs ipc call launcherWindow cycleStyle`

### Window Switcher

`modules/switcher/WindowSwitcher.qml`

Hyprland-aware window switcher with live thumbnails (`WindowThumbnail.qml`) and a search box.

### Panorama

`services/Panorama.qml`, `modules/panorama/`, `shaders/panorama.frag`

Your workspaces as cards on a strip that bends round you. A workspace switch draws the screen back into its card, swings the strip round to the next one and settles on it; the bar stays where it is. The three-finger swipe carries the strip under your fingers. ALT + TAB shows the whole ring as the overview: arrows, the wheel or a drag turn it, Enter or a click goes there, Esc goes back, G switches to the grid (P in the grid comes back).

- **How a switch is covered:** Hyprland switches the instant a key is pressed, so while switches use the panorama the shell takes over your workspace binds at runtime (it finds them with `scripts/keybinds.py`; nothing in `hypr/` is rewritten). Each becomes a Lua function that hands the switch to the shell, which pictures the screen, covers it with that picture, and only then lets Hyprland switch underneath. If the shell isn't running the keys switch by themselves, and they do anyway if it hasn't answered within half a second. Hyprland's own workspace animation is off meanwhile (the scratchpad keeps its own).
- **Switching without it:** "Hyprland's slide" reloads the Hyprland config, which puts every bind, the swipe and the workspace animation back as your files have them. "None" keeps your binds and swipe as they are but turns Hyprland's workspace animation off, so switches cut straight across. The overview works either way.
- **The pictures:** each workspace is pictured as you leave it, shortly after you reach it, and after its windows open, close or move. A workspace not seen since the shell started is put together from its windows over the wallpaper. Each picture is the screen's size, about 9 MB of GPU memory at 1920×1158; a workspace that goes away takes its picture with it. At rest the panorama is a one-pixel surface, and nothing animates.
- **Settings:** in the Customizer, chapter X (The Panorama), or `~/.config/quickshell/panorama.json`: `switching` (`panorama`, `hyprland` or `off`; an older `transitions` true/false still reads as `panorama`/`hyprland`), `gestures`, `view` (`panorama` or `grid`), `duration` (ms), `curve` (0–1), `depth` (0.15–0.7).
- **Debugging:** start the shell with `QS_PANORAMA_DEBUG=1` to log each step (`PANO …`); `qs ipc call panorama state` shows each screen's state and pictures.

- **On Umbriel** the strip is a shader of Umbriel's own switch (`shaders/umbriel_panorama.glsl.in`), which gives it both workspaces live, so nothing is pictured or routed. The swipe always carries it, the overview is Umbriel's, and of the settings `switching`, `duration`, `curve` and `depth` count.

**IPC:** `qs ipc call panorama overview` (also `close`, `go <id>`, `turn <±n>`, `pick`, `switching panorama|hyprland|off`, `transitions on|off|toggle`, `view panorama|grid`, `state`)

### Network Panel

`modules/network/NetworkPanel.qml`

The airwaves round this computer, in two tabs (Wi-Fi · Bluetooth). Each tab's head shows its radio's state and has its own switch.

**Wi-Fi** (`WifiPanel.qml`) opens the Wi-Fi sign out into a map of the networks round you (`WifiFan.qml`). The computer sits at the foot of the sign and its four bars arc over it, a quarter of the signal strengths each with the strongest innermost. Every network the radio hears sits on the bar of its strength, closer and brighter the stronger it is. 2.4 GHz has the left of the fan and 5 GHz (then 6 GHz) the right, in channel order, so a crowded channel shows as a cluster; a network on both bands appears on both sides. The network in use is a disc in the theme's accent tethered to the computer, and its bar is lit. Saved networks are ringed, hidden ones are specks. Under the fan are the connection (address, live down/up rates and the last minute of traffic) and the networks in range, each with its signal as a small Wi-Fi sign. Pointing at a row lights its network on the fan and pointing at a network lights its row.

Picking a band: clicking a row joins the network on whichever band NetworkManager prefers. A network on more than one band shows a chip per band with its signal there (`2.4 GHz 95%`, `5 GHz 64%`): a chip joins on that band, and so does clicking the network on its side of the fan. For a network that needs a password, the chip chooses the band the password form joins on. The connection's own chips show the band in use, and the other chip moves it over. A saved network is brought up on the chosen access point (`nmcli connection up … ap <BSSID>`) without changing its profile; a new one is created on that access point and then released, so its profile isn't tied to one band afterwards.

Opening the panel rescans if the last scan is more than 30 s old, and a scan lights the bars outwards in turn. Traffic is sampled from `/proc/net/dev` only while it's on screen.

**Bluetooth** (`BluetoothPanel.qml`) puts the devices in orbit round the computer (`OrbitMap.qml`): connected ones on the inner orbit, tethered to it and ringed by their battery; paired ones on the middle orbit; ones a scan found on the outer, dashed one. A device glides to its new orbit as it pairs or connects, and a scan sends rings out from the computer. Below, the devices are listed as Connected, Paired and Nearby. It does its own pairing, no blueman needed:

- Click a device to pair it (which also trusts and connects it), connect it or disconnect it. Hover a paired device for **trust** (the shield: whether it may connect by itself) and **remove**.
- PIN, passkey and "does it show this code?" questions appear as a card under the orbits (`BluetoothPrompt.qml`), as do untrusted devices asking to connect (Deny / Allow / Always allow). The panel opens itself when one comes in.
- The eye icon makes this computer discoverable, so a phone can pair from its side.

Quickshell registers no BlueZ pairing agent, and without one bluetoothd refuses PIN/passkey pairing and turns away untrusted devices. `scripts/bluetooth_agent.py` is that agent: `services/Bluetooth.qml` runs it and talks to it in JSON lines (the protocol is in the script's docstring). It needs `python-gobject`; without it pairing falls back to Quickshell's own, which only handles devices that need no code.

**IPC:**
```bash
qs ipc call networkPanel changeVisible wifi
qs ipc call networkPanel changeVisible bluetooth
```

### Media Panel & CAVA

`modules/media/MediaPanel.qml` + `modules/media/CavaPanel.qml`

Full media controls with album art, seek bar, and a CAVA audio visualizer panel. A separate `Visualizer` component (`components/Visualizer.qml`) renders bar-style audio at the top and bottom of the screen (togglable).

**IPC:**
```bash
qs ipc call mediaPanel toggle
qs ipc call visBottom toggle   # full-screen CAVA visualizer
```

### Calendar

`modules/calendar/CalendarWindow.qml` + `ClockWindow.qml`

Popup calendar with a full clock display.

### OSD

`Osd/OsdWindow.qml` + `Osd/OsdPill.qml` + `services/Osd.qml`

The volume and brightness OSD, at the bottom centre (above a bottom bar) on the overlay layer, so it shows over fullscreen video too. It drops in as a bead holding its sign, opens into a pill, and folds back into the bead when it goes.

- **Brightness** — a drawn sun whose rays grow and turn with the level and whose glow lights the pill; below a fifth it wanes to a crescent moon. The meter is a strip of night sky that the daylight floods, putting out the stars as it reaches them. Every step sends a glint along the light.
- **Volume** — a speaker whose three waves light in turn, over a waveform that stands taller the louder it is. Every step sends a wavefront out of the speaker that bounces the bars as it rolls past. It names the output (headphones, speaker, HDMI) and shows when a new one takes over. Muted, the waveform goes flat. Past 100% (wpctl lets the keys run on), the bars clip and run hot.
- Brightness changes arrive through inotify on the backlight (the kernel notifies every write), so the OSD shows at once without polling. A key pressed at either end of the range shows it too.
- The desktop theme gives it its corners, frame, type and colours.

### Keybinds Manager

`modules/keybinds/KeybindsPanel.qml` + `services/Keybinds.qml` + `scripts/keybinds.py`, `scripts/keybinds-umbriel.py`

Every Hyprland bind in `~/.config/hypr/*.lua` (`hyprland.lua`, `quickshell.lua`, …), on a drawn keyboard and in a list, to add, change and delete. **SUPER + /** opens it.

- **The keyboard** shows one modifier layer at a time: the keys bound with those modifiers held light up in their action's colour, with the app's own icon on a launcher's key and the number on a workspace's. Pick the layer with the chips above it, by clicking the modifier keys, or peek by holding the real ones. Media keys and the mouse (buttons and scroll) have a row underneath. Two binds on one key get a red dot.
- **The list** keeps the config's own grouping: each heading is the comment above a group of binds. A loop's binds (the workspaces 1–10) share a row and are read-only, since changing them means changing the loop.
- **Hover** a key or a row to see what it runs, where it's written (`file:line`) and its options; **click** a free key to bind it; **double-click** a bind to edit it.
- **The editor** takes the shortcut by recording it (Hyprland steps aside into an empty submap meanwhile, so the keys you press don't fire their binds; Escape or 15 s leave it), by clicking a key on the keyboard, or from the modifier toggles. Anything already on that combo is named, and can be replaced. The action is a command (with your installed apps and common media/screenshot commands to hand), one of the shell's panels (from `ipc-commands.json`), a window or workspace action, or any Lua dispatcher. Options are Hyprland's bind flags (lock screen, repeat, on release, …) and an optional label (`description`). The line it'll write shows as you go.
- **Saving** rewrites only what changed on the line and keeps the rest as written (`mainMod ..`, variables such as `terminal`, alignment, other options). New binds go under the heading that suits them; that's adjustable. Before anything is written, the change goes through `luac -p` and a dry run of the config, and the running Hyprland builds the new action once to check it. The old file is kept in `~/.cache/quickshell/keybinds/` (the last 30 per file). Hyprland's own file watch reloads it; if Hyprland then reports a config error it didn't have before, the file is put back. **Undo** (in the toast, or Ctrl+Z) restores the previous version, but not over edits made since.

Keys: `/` search, `N` new bind, `Enter` edit and `Delete` delete the selected bind, `Ctrl+Z` undo, `Esc` back out. Reading the config runs it in a sandbox (`scripts/keybinds-probe.lua`, with Lua 5.5 like Hyprland): a stand-in `hl` records the binds, and nothing the config does is carried out.

**On Umbriel** the binds are the `[keybinds]` of `~/.config/umbriel/config.toml` and the files it includes. The editor offers Umbriel's own actions and options (repeat, on release, while locked, …). A bind's label is the comment at the end of its line. Umbriel gives a key to one bind only, the last it reads, and `config.toml` comes after the files it includes; a bind that would lose out to another file's isn't saved. A change has to pass `umbriel config validate` on a scratch copy before it's written; backups and undo are the same.

**IPC:** `qs ipc call keybinds toggle` (also `open`, `close`)

### Screenshots

`scripts/screenshot` + `services/Screenshot.qml` + `modules/screenshot/`

Every screenshot is followed by a notification with the shot across it. Click it (or **Edit**) to open it in the editor; **Copy** puts it on the clipboard, and **Rename** takes a new name right on the toast.

| Keys | Takes |
|---|---|
| **Print** | the focused screen, saved |
| **SHIFT + Print** | an area or a window, saved |
| **CTRL + Print** | an area or a window, only to the clipboard |

Shots are saved in `~/Pictures/screenshots` as `screenshot_<date>_<time>.png` (set `SCREENSHOT_DIR` in Hyprland's environment for another folder). The System panel's *Screenshot* button saves an area and copies it as well. A shot taken only to the clipboard waits in `~/.cache/quickshell/screenshots` until **Save** or **Save as** on its toast, or Save in the editor, moves it into the folder; ones never saved are cleared after a day.

**The editor** covers the screen, on the desktop theme's frame. Above: the folder and the file's name, to change, the size it'll be, and Delete (to the bin), Copy and Save. Below: the tools, the colour, size and fill, and undo/redo.
- **Tools** — select (V), pen (P), highlighter (H), line (L), arrow (A), box (R), ellipse (O), text (T), numbered steps (N), pixelate (B) and crop (C). Shift keeps a stroke straight, turns a line in steps of 15° and makes a box square. F fills boxes and ellipses and puts text on a label; 1–3 pick the size.
- **Select** picks a mark to drag about; a colour, size or fill picked then changes it, Delete removes it, and a double-click on text edits it. Typing text, Enter finishes and Shift+Enter starts a new line.
- **Crop** shows the whole shot again: drag a new crop or pull an edge of the one there; Enter applies it, Esc leaves it as it was.
- **Save** (Enter or Ctrl+S) writes the marks and the crop into the file under the name in the field, and the old file goes; with nothing drawn, a new name only renames it. A name that's taken is refused. **Copy** (Ctrl+C) puts the shot as it is now on the clipboard. Ctrl+Z and Ctrl+Shift+Z undo and redo, F2 goes to the name, and Esc steps back out, then closes (asking first if there's anything unsaved).

**IPC:** `qs ipc call screenshot edit <file>` opens any image in the editor · `qs ipc call screenshot last` the newest shot

### Screen recording

`scripts/screenrecord` + `services/ScreenRecord.qml`

Record from the edge line's pill or the System panel's *Screen* tab: the focused monitor until you stop it, saved to `~/Videos/recordings` as `recording_<date>_<time>.mp4` (or set `RECORDING_DIR`). Both have the **system sound** switch: on (the default), the recording takes what the default output plays, through its monitor source; off, it's silent. It's for the next recording, and is kept in `screenrecord.json`. A notification says where the video went (click it, or **Play**, to watch it; **Show in folder**), or why nothing was recorded; one whose sound source can't be opened is recorded without it, and says so.

wf-recorder only records sound it's given a source for (`-a`), which is why recordings from the old Record button had no sound at all.

The recording runs on its own, so a reload of the shell doesn't stop it; the shell follows it through `$XDG_RUNTIME_DIR/quickshell-screenrecord.json`. From a terminal or a keybind: `scripts/screenrecord start [sound|mute]`, `stop`, `toggle [sound|mute]` (`RECORDING_GEOMETRY="x,y wxh"` records only that part of the screen).

**IPC:** `qs ipc call screenRecord toggle` (`start`, `stop`, `sound <true|false>`, `status`)

### Screen sharing

`scripts/share-picker` + `services/ScreenShare.qml` + `modules/sharepicker/` (Hyprland and Umbriel)

When an app asks to share the screen, the desktop itself is the picker. It opens on a grab of the screen and pulls back: the screen shrinks to a picture of itself with its windows alive in their places, a scrolling layout's off-screen columns showing past its edges, and the workspaces line up on a shelf underneath. The bar and labels are on the desktop theme's frame, in its words.

Bright means shared: what's under the pointer stays lit and the rest goes down.

| To share | Do |
|---|---|
| a window | click it, on the screen or on a workspace's card |
| the whole screen | click the desktop (anywhere that isn't a window) |
| a workspace | click its card between the windows, or its name. It stays on that workspace when you go elsewhere, so a call can keep watching one while you work in another |
| a region | drag on the screen, even across windows. Pull its edges or drag it about, then **Share this region** or Enter |

Tab or the arrows step through everything, Enter or Space shares, and **R** (or the box on the bar) lets the app remember the choice. Esc or a right click lets go of a region, then cancels; a click on nothing cancels too. The wheel slides the screens sideways when windows reach past the view.

It's set in `~/.config/hypr/xdph.conf`, which new installs get from `dotfiles-defaults/`:

```
screencopy {
    custom_picker_binary = $HOME/.config/quickshell/scripts/share-picker
}
```

and on Umbriel in `~/.config/xdg-desktop-portal-umbriel/config.toml`:

```toml
[screencast]
chooser_cmd = "~/.config/quickshell/scripts/share-picker --umbriel"
```

The portal reads that when it starts, so after adding it run `systemctl --user restart xdg-desktop-portal-hyprland` (or `xdg-desktop-portal-umbriel`; this ends any share in progress) or log in again. To try the picker without the portal, run `scripts/share-picker --preview`: it opens on the desktop as it is and prints what it would have answered.

If the shell can't be reached, or reloads mid-pick, the portal's own picker takes over; `$XDG_RUNTIME_DIR/quickshell-share-picker.log` says what each request came to, and why it fell back. The portal stands still while a picker is open, shares already running included, so one left unanswered gives up after three minutes. The picker isn't told which app is asking, and an app with a remembered choice doesn't ask at all.

**IPC:** `qs ipc call sharePicker open <socket>` is how the script reaches the shell; there's nothing to bind

---

## Notes Drawer

`components/NotesDrawer.qml` — slides up from the **bottom center** of the screen (900 px wide hover zone).

Features:
- Multiple **categories**, each independently named and configurable
- Per-category **shell command** — executed with `$text` / `$note` substitution when a note is clicked
- Per-category **keep-open** flag — opens a `kitty --hold` terminal so output stays visible
- Default action (no command set): copies note text to clipboard via `wl-copy`
- Sort toggle (newest-first / oldest-first)
- Add / edit / delete notes with optional subtext
- State persisted to `~/.config/quickshell/notes.conf`

---

## Clipboard Manager

`modules/clipboard/` + `shaders/scroll.frag` + `shaders/scroll_sway.vert`

**SUPER + V** hangs a scroll from the pointer, wherever that is: a cord over a pin, a rod, and the sheet let down from it. What's further down is still wound on the roll at its foot, which turns and thins as you scroll. Where there's no room below the pointer it's drawn up out of the roll instead. Each desktop theme has its own make of it (brocade and a vermilion seal, damask and wax, fanfold paper, a lit tube…).

Four ribbons at the head are its sections; it opens at the one it was left at:

| Section | Content |
|---|---|
| Clipboard | What's been copied, text and pictures, newest first (`cliphist`) |
| Emoji | `files/emoji.json`, searched by name, category or the emoji itself |
| Kaomoji | `files/kaomoji.json`, searched by text or category |
| GIFs | From [KLIPY](https://klipy.com): what's trending, or what you search for (`services/Klipy.qml`) |

- **Copy** an entry with a click or Enter: it's stamped, and the scroll rolls up.
- **Drag** a clip out into another window: text goes as text, a picture as a file (a terminal types its path).
- **Keys:** type to search, ↑ ↓ PgUp PgDn choose (← → too among the emoji and GIFs), Tab and Shift+Tab turn to the next section and back.
- **Close** it with Esc, a click anywhere else, or the same keys again.
- **Wipe** the history with the bin at the end of the search; it asks first.
- **GIFs** need a KLIPY key of your own, free from [partner.klipy.com](https://partner.klipy.com): paste it into the search there and press Enter. The key button at the end of the search changes it later, and the bin that's there then forgets it. A GIF is copied as its link, since KLIPY doesn't allow copies of its files to be kept. The key is saved in `~/.local/share/klipy/config.json`, outside this repository so that it's never committed, where `contentFilter` (`off`, `low`, `medium` or `high`; `medium` unless set) can be added too. KLIPY is only contacted while the GIF section is open; a new key allows 100 requests an hour.

The cloths and prints are drawn beforehand into `files/scroll/` by `scripts/bake-scroll-tiles.py` (it needs `numpy` and Pillow, and only to change them).

**IPC:** `qs ipc call clipboardManager changeVisible`

---

## Power Menu

`modules/power/` — **SUPER + P**. Lock, sleep, log out, restart and shut down, staged in the desktop theme's own world: one scene per theme (`<Name>Power.qml`, built on `PowerScene`; `PlainPower` without a theme). The screen is grabbed as it opens, so each scene grows out of the desktop and shrinks back into it.

| Theme | The menu | Shutting down |
|---|---|---|
| *(none)* | Five tiles over the frosted desktop, each turning into a circle in its own colour | The tile grows to fill the screen |
| HUD | A game's pause menu with a blinking cursor, and your player card | GAME OVER (a restart: CONTINUE? 3, 2, 1) |
| Mainframe | An ncurses dialog on a phosphor CRT, each action beside its real command | The command is typed, systemd's stop log scrolls, the tube collapses to a dot |
| Astral | An orrery: five worlds on their orbits round a star | The system falls into a singularity (a restart jumps to hyperspace) |
| Still | One breathing circle and five words; a pebble rolls to the one you point at | A long exhale |
| Cave Abode | Paper talismans on a cinnabar cord | The talisman burns; its seal hangs in the dark as the world turns to ink |
| Neon Noir | Vertical katakana neon signs in the rain | The signs short out one by one |
| Wabi-sabi | Brushed kanji on washi; an ensō drawn round the one you point at | The ensō closes, cracks and is mended with gold |
| Art Deco | The Express Elevator's floor dial and buttons | The gilded lift doors slide shut |
| Cathedral | Lancets and candles under the rose window | Compline: the candles are snuffed one by one |
| Broadsheet | A front page, the desktop as its halftone photograph, five stories | The story is stamped, the page spins away: -30- (a restart spins in an EXTRA) |
| Wasteland | A breaker panel of levers and caged lamps | A lever thrown, the lamps die, the blast shutter slams down |
| Observatory | The astrolabe, turned to tonight's sky, ringed by five brass stations | The dome's shutters close: "clear skies" |
| Abyss | An engine order telegraph, the depth and the boat's readings beside it | ABANDON SHIP is rung and the boat floods (a log out surfaces) |
| Devaloka | Five diyas on an aarti thali under the Konark wheel and the panchang | The lamps go out; moksha's flame rises away |
| Siege | War banners on the battlements between torches, your arms above | The host strikes camp: the banners are lowered, the torches go out |
| Sekiro | A Sculptor's Idol's menu by moonlight: Rest, Meditate, Return, Resurrect, Immortal Severance | Immortal Severance: a cut of blood across the screen, 不死断ち, darkness (Return closes the night in round 竜の帰郷; Resurrect writes 回生) |
| Grimoire | Five trumps of the tarot dealt face down and turned over: the High Priestess, the Moon, the Hermit, the Wheel and Death | The card is drawn up and burns away like a page held to a candle, and the dark closes in: "Death" |

Lock and sleep hand over to the lock screen straight away (sleep suspends once it's locked). Log out, restart and shut down play their ceremony first, and Esc or a click still turns it back; the last frame then stays up while the session ends. If the command is refused (an inhibitor, a password prompt), a notification says why and the menu comes back. Keys: arrows or Tab, Enter, 1–5 or L S O R P, Esc.

**IPC:** `qs ipc call powerMenu toggle`

---

## GitHub Contributions

`components/GhPopout.qml` — slides in from the **right 2 px edge** of the screen.

Displays a 40-week (280-day) contribution heatmap fetched from the `github-contributions-api.jogruber.de` public API. The username is set in `services/Github.qml` (`author` property). Refreshes every 10 minutes.

---

## Wallpaper

### Swatch Deck Picker

`modules/wallpaper/Wallpaper.qml` + `SwatchCard.qml`, `CardPicture.qml`, `SpectrumRibbon.qml`, `WallpaperBackdrop.qml`; colours from `services/WallpaperSwatches.qml`

Every wallpaper in your wallpaper folder (`~/Pictures/wallpapers/` unless you change it; images, GIFs and videos) is a paint-chip card **dressed in the colour scheme it would give your desktop**: the card is the scheme's surface, its text the on-surface colour, and a strip of chips shows primary, secondary, tertiary, container and surface with their hex codes. The cards are held fanned out like a hand along the bottom of the screen. Behind them the whole screen previews the card in front at full size, and the picker's own accents take on that card's colours, so browsing is trying each wallpaper on before you set it.

- **Sources:** Local, Favourites (press <kbd>F</kbd>), and Wallhaven search results.
- **Sort:** by name, newest first, or **by colour**. Colour sort goes round the hue wheel of each scheme's source colour, so the deck becomes a spectrum (grey schemes come last).
- **Spectrum ribbon:** the whole deck as one strip of colour under the header. A bracket marks the cards in hand and ticks mark favourites. Hover for a glimpse of any wallpaper; click or drag to jump there.
- **Peek:** hold <kbd>Space</kbd>, or tap it to keep it, and the deck steps aside for an unobstructed look. Clicking the picture does the same.
- **Live preview:** the play button in the header (or <kbd>V</kbd>) makes videos and animated GIF/WebP wallpapers play in the preview, and in the card in front, instead of a still of them. It's remembered (`wallpaperLivePreview` in `settings.json`), and the button only shows when the folder has something that moves.
- **Choosing a card:** the card you set leaves the hand and comes slowly to the middle of the screen while the rest of the hand is put away. It lights up as it's set: the "current" tag pops, a ring goes out from it and light crosses its picture. Then the picture grows into the wallpaper and the picker fades away over the wallpaper itself. A Wallhaven result waits in the middle while it downloads (<kbd>Esc</kbd> sends it back to the deck). This can be turned off in the settings: the wallpaper then changes straight away and the deck stays open.
- **Themes:** it follows the active desktop theme: corner radii, fonts, and the theme's frame on the card in front.
- **Looks:** <kbd>D</kbd> (or the look button in the header, or the gear's settings) cycles three designs, saved as `wallpaperPickerDesign`: the **deck** of swatch cards above; the **fan**, blades of whole wallpapers opening from a numbered dial that you can drag anywhere along the screen's edge (double-click it to send it back to the right edge); and the **carousel**, whole-wallpaper cards on a ring in 3D, the one in front flat in the middle. In the fan and the carousel, the chosen wallpaper opens over the whole screen.

The schemes come from `scripts/wallpaper-palettes.py`. It runs `matugen image … --dry-run` with the same options as setting a wallpaper (nothing is applied), so a card shows exactly the scheme you will get. It only runs while the picker asks, niced and three images at a time, with the cards in view first. Each file is read once and cached in `~/.cache/quickshell/wallpaper-palettes.json`, keyed by file name and mtime.

**Keys:** <kbd>←</kbd><kbd>→</kbd> or the wheel to browse, <kbd>Home</kbd>/<kbd>End</kbd>, <kbd>PgUp</kbd>/<kbd>PgDn</kbd>, <kbd>R</kbd> random card, <kbd>Enter</kbd> set, <kbd>F</kbd> favourite, <kbd>S</kbd> sort, <kbd>Space</kbd> peek, <kbd>V</kbd> live preview, <kbd>D</kbd> next look, <kbd>Tab</kbd> next source, <kbd>/</kbd> search (Wallhaven), <kbd>Esc</kbd> close. You can also drag anywhere to turn the deck. Click a card to bring it to the front, then click the front card (or double-click any card) to set it.

Setting a wallpaper goes through `services/WallpaperEngine.qml`, which plays the desktop theme's transition and regenerates the colour scheme with matugen.

**Settings:** the gear at the top right opens four settings. The three fields are each applied with <kbd>Enter</kbd>, the switch as it's clicked:
- **Wallpaper folder:** where the picker looks, and where Wallhaven downloads are saved. If the folder doesn't exist, it offers to create it.
- **Wallpaper command:** empty, Quickshell draws the wallpaper. Set it (e.g. `swww img {}`, where `{}` is the file) to have another tool do it: the wallpaper layer then makes no windows, so the desktop theme's layer and video wallpapers go with it.
- **Wallhaven API key:** optional; it unlocks NSFW results. The picker asks Wallhaven whether it accepts the key.
- **Setting a wallpaper:** on (the default), the chosen card grows into the wallpaper and the picker closes; off, the wallpaper changes straight away and the deck stays open for more browsing (`wallpaperAnimateChoice`).

They're saved in `settings.json` (see [Settings](#settings)), and `scripts/setwall` reads the folder from there too.

**IPC:** `qs ipc call wallpaper toggle`, `qs ipc call wallpaper wallhaven`, `qs ipc call wallpaper set <path>`

### Wallhaven Browser

`modules/wallpaper/WallhavenPanel.qml` + `services/Wallhaven.qml`

The picker's Wallhaven tab browses [Wallhaven](https://wallhaven.cc) with full API parameter support: categories, purity, sorting, order, top-range, minimum resolution, aspect ratios, search query, and API key. All options are persisted in `SettingsConfig`, and changes trigger an automatic re-fetch. Results load page by page as you near the end of the deck. Their cards wear the colours Wallhaven reports for each image. Setting one downloads it to the wallpaper folder first, with the progress shown on the card and the button.

---

## Media Features

All four media features share the same two-layer pattern: a Python backend server started automatically by a QML service, and a QML module that drives the UI.

### Anime

- **Script:** `scripts/anime_server.py`
- **Service:** `services/Anime.qml` — starts server, polls `http://127.0.0.1:5050/health`
- **Module:** `modules/anime/` — Browse · Library · Detail · Stream views

Wraps the [AllAnime](https://allanime.day) GraphQL API (same source as `ani-cli`). Resolves multi-provider stream links and returns direct video URLs for MPV.

**Setup:**
```bash
python -m venv ~/ani-env
~/ani-env/bin/pip install flask requests
```

> Venv path is hardcoded in `services/Anime.qml` line 148. Edit that line to change it.

**Port:** `http://127.0.0.1:5050`  
**Library:** `~/.local/share/quickshell/anime_library.json`  
**IPC:** `qs ipc call animePlayer toggle`

---

### Manga

- **Script:** `scripts/manga_server.py`
- **Service:** `services/Manga.qml` — starts server, polls `http://127.0.0.1:5150/health`
- **Module:** `modules/manga/` — Browse · Library · Detail · Reader views

Scrapes [WeebCentral](https://weebcentral.com) using `curl_cffi` (Firefox TLS fingerprinting to bypass Cloudflare, with a `requests` fallback). Additional features:
- Favorites with automatic new-chapter detection (checked every 15 minutes)
- Chapter downloads to `~/.local/share/quickshell-manga/downloads/`
- Image proxy at `/image?url=` to bypass CDN user-agent checks

**Setup:**
```bash
python -m venv ~/.venv/manga
~/.venv/manga/bin/pip install curl_cffi requests
```

> Venv path is hardcoded in `services/Manga.qml` line 137. Edit that line to change it.

**Port:** `http://127.0.0.1:5150`

| Path | Contents |
|---|---|
| `~/.local/share/quickshell-manga/favorites.json` | Favorites list |
| `~/.local/share/quickshell-manga/downloads/` | Downloaded chapters |
| `~/.local/share/quickshell/manga_library.json` | In-shell reading library |

**IPC:** `qs ipc call mangaReader toggle`

---

### Novel

- **Script:** `scripts/novel_server/` (entry: `main.py`)
- **Service:** `services/Novel.qml` — starts server, polls `http://127.0.0.1:5151/health`
- **Module:** `modules/novel/` — Browse · Library · Detail · Reader views

Uses the `freewebnovel` provider (the registry supports more; switchable at runtime from the UI or via):
```bash
curl -X POST http://127.0.0.1:5151/provider/switch \
  -H 'Content-Type: application/json' \
  -d '{"provider":"freewebnovel"}'
```

| Provider name | Source |
|---|---|
| `freewebnovel` | freewebnovel.com |

**Setup:**
```bash
python -m venv ~/novel-env
~/novel-env/bin/pip install curl_cffi requests
```

> Venv path is hardcoded in `services/Novel.qml` lines 144–146. Edit those lines to change it.

> The `scripts/novel_server/__pycache__/` bytecode targets Python 3.14. It is regenerated automatically on older versions — no action needed.

**Port:** `http://127.0.0.1:5151`  
**Library:** `~/.local/share/quickshell/new_novel_library.json`  
**IPC:** `qs ipc call novelReader toggle`

---

### Spotify Lyrics

- **Service:** `services/LyricsService.qml`
- **Helper:** `scripts/spotify-lyrics/` (Go, standard library only)
- **Shown in:** the media panel, and the *Lyrics* desktop widget (`modules/desktopwidgets/LyricsWidget.qml`)

Watches Spotify over MPRIS. On a track change, runs the helper with `go run`; it asks Spotify for the track's time-synced lyrics the way the web player does (as [spotify-lyrics-api](https://github.com/akashrchandran/spotify-lyrics-api) does), so there's no server to keep running. It signs in with your Spotify web session's `sp_dc` cookie; the access token that buys lasts an hour and is cached in `~/.cache/quickshell/spotify-token.json`.

When there's no cookie, Spotify refuses it, can't be reached, or has no lyrics for the track or only unsynced ones, the helper falls back to [LRCLIB](https://lrclib.net) (free, no account), looking the track up by title, artist, album and length. Only synced lyrics are taken from it; LRCLIB matches more than 3 seconds off the track's length are skipped as a different cut. Spotify's unsynced lyrics are kept only when LRCLIB has none.

**On the desktop:** the *Lyrics* widget sets the line being sung between the one before and the one after, straight on the wallpaper: no frame, only the desktop theme's type. Drag it anywhere, like the other desktop widgets; its lines are set to the side of the screen it stands on (left, middle or right). With no synced lyrics to show (nothing playing, none for the song, still being fetched) it shows nothing and can't be grabbed, so place it while a song with lyrics plays, or on the miniature in the Themes panel's Widgets tab (**ALT + SHIFT + W**), where a sample stands in. Paused, the lines dim, and after half a minute they go. Switch it there, in chapter VI of the Customizer, or with `qs ipc call widgets enable lyrics` (`disable lyrics`).

**Setup:**

1. Install Go (`./install.sh --extras` does too):
   ```bash
   sudo pacman -S go
   ```
   The first fetch builds the helper, which takes a few seconds; later ones reuse the build.

2. *(Optional: without it, lyrics come from LRCLIB.)* Log into [open.spotify.com](https://open.spotify.com) and copy the value of its `sp_dc` cookie (browser dev tools → Application/Storage → Cookies). Then, with Spotify playing, open the media panel and click the key next to the track's name, paste the cookie and press Enter. The panel asks Spotify whether it takes the cookie and says so; once it does, the lyrics show.

   The cookie is saved in `~/.config/quickshell/lyrics.json`, which git ignores and only you can read. You can also edit that file by hand; the shell picks up changes by itself:
   ```json
   { "sp_dc": "AQ..." }
   ```
   If Spotify refuses the cookie, the key turns red and LRCLIB stands in until you set a new one; `qs log` says why.

To try the helper by hand:
```bash
cd ~/.config/quickshell/scripts/spotify-lyrics
SP_DC=$(jq -r .sp_dc ../../lyrics.json) go run . <track id>   # or -check, to test only the cookie
go run . -title "Song" -artist "Artist" -album "Album" -duration 215 -- <track id>   # LRCLIB only (no SP_DC)
```

---

## AI Chat

### Aikira (Character Chat)

**aikira/** — a full AI roleplay / character-chat system with a FastAPI + PostgreSQL backend.

**Architecture:**

| Component | Role |
|---|---|
| `aikira/Aikira.qml` | Root panel (1100×720), drives streaming and reroll logic |
| `aikira/AppState.qml` | Singleton state: characters, personas, proxies, conversations, messages |
| `aikira/Api.qml` | REST client for `http://127.0.0.1:7842/api/v1` |
| `scripts/aikira/run.py` | FastAPI server entry point |
| `scripts/aikira/aikira-stream.py` | SSE streaming helper called per message |
| `scripts/aikira/app/` | FastAPI app (routes, models, config) |
| `scripts/aikira/alembic/` | Database migrations |

**Features:**
- Multi-character library with per-character first messages and system prompts
- User personas (selectable per-conversation)
- Proxy management with live connectivity testing
- Conversation history with rename support
- SSE token streaming rendered in real-time
- Response reroll — generates alternatives in-memory; navigate with `←` / `→`
- Views: Chat · Character Editor · Character Browser · Proxy Manager · Persona Selector

**Backend setup:**

The backend is a standalone FastAPI service. A systemd unit file is provided at `scripts/aikira/aikira.service` for persistent operation:

```bash
# Install dependencies
cd scripts/aikira
python -m venv .venv
.venv/bin/pip install -r requirements.txt

# Configure (copy and edit the .env)
cp .env.example .env   # replace YOUR_PASSWORD with your PostgreSQL password
# Configure model endpoints and API keys in Aikira's Proxy Manager

# Run database migrations
.venv/bin/alembic upgrade head

# Start the server
.venv/bin/python run.py
```

To run as a systemd user service:
```bash
cp scripts/aikira/aikira.service ~/.config/systemd/user/
# Edit WorkingDirectory and ExecStart paths in the unit file
systemctl --user enable --now aikira
```

**IPC:** `qs ipc call aikiraChat changeVisible`

---

### Ollama Chat

`components/OllamaChat.qml` + `services/OllamaService.qml`

Local LLM chat using a running [Ollama](https://ollama.com) instance. The service fetches available models from `http://127.0.0.1:11434/api/tags` and streams responses via `curl` to `/api/chat`. Supports multi-turn history, model selection, and response cancellation.

**Requires:** Ollama running locally (`ollama serve`).

**IPC:** `qs ipc call ollamaChat changeVisible`

---

## Theming & Colors

Colors are defined in `colors/Colors.json` and exposed as a QML singleton via `colors/Colors.qml`. The `SettingsConfig` singleton (`settings/SettingsConfig.qml`) exposes two color-scheme properties:

| Property | Values |
|---|---|
| `matugenScheme` | `material`, `vibrant`, `expressive`, … |
| `matugenTheme` | `dark`, `light` |

These are consumed by `config/Appearance.qml` / `config/AppearanceConfig.qml` and the Wallhaven service (which passes them to the `setwall` script for palette generation).

Settings are persisted to `~/.cache/quickshell/settings.json` and reloaded automatically when the file changes externally, enabling live color updates from tools like `matugen`.

---

## Settings

All persistent UI settings are managed by `settings/SettingsConfig.qml` and stored at:
```
~/.cache/quickshell/settings.json
```

Settings include: color scheme, music visualizer toggle, pinned apps, dock visibility / auto-hide / music player display, the wallpaper folder, Wallhaven API parameters, and the app grid layout.

---

## IPC Reference

All panels are controlled through Quickshell's `IpcHandler` system. Use `qs ipc call` from a terminal or bind commands in your compositor's config.

| Target | Command | Notes |
|---|---|---|
| `animePlayer` | `qs ipc call animePlayer toggle` | Left-anchored panel |
| `mangaReader` | `qs ipc call mangaReader toggle` | Left-anchored panel |
| `novelReader` | `qs ipc call novelReader toggle` | Right-anchored panel |
| `mediaPanel` | `qs ipc call mediaPanel toggle` | Centered panel |
| `controlCenter` | `qs ipc call controlCenter changeVisible` | Left slide-in |
| `notifications` | `qs ipc call notifications toggleDnd` | Do not disturb (`setDnd <bool>`, `clear`) |
| `nightLight` | `qs ipc call nightLight toggle` | Night light via hyprsunset, or gammastep on niri and Umbriel (`setTemperature <kelvin>`) |
| `networkPanel` | `qs ipc call networkPanel changeVisible [wifi\|bluetooth]` | Bottom-right panel |
| `clipboardManager` | `qs ipc call clipboardManager changeVisible` | Clipboard, emoji, kaomoji and GIFs, hung from the pointer (SUPER + V) |
| `powerMenu` | `qs ipc call powerMenu toggle` | Power menu, staged by the desktop theme (SUPER + P) |
| `ollamaChat` | `qs ipc call ollamaChat changeVisible` | Centered panel |
| `aikiraChat` | `qs ipc call aikiraChat changeVisible` | Centered panel |
| `launcherWindow` | `qs ipc call launcherWindow toggle` | Left-edge launcher (`style dial\|trie\|catalogue`, `cycleStyle`) |
| `wallpaper` | `qs ipc call wallpaper toggle` | Wallpaper picker (swatch deck) |
| `visBottom` | `qs ipc call visBottom toggle` | Full-screen CAVA visualizer |
| `keybinds` | `qs ipc call keybinds toggle` | Keybinds manager (SUPER + /); on niri, its list of hotkeys |
| `customizer` | `qs ipc call customizer toggle` | The Customizer (SUPER + I); `open <chapter>` (`edgeline`, `edgeTabs`, …), `close` |
| `windowLook` | `qs ipc call windowLook set <option> <value>` | Window settings, not on niri (`reset <option>`, `resetAll`, `get <option>`) |
| `barSettings` | `qs ipc call barSettings toggle` | The Customizer at the bar (SUPER + B) |
| `screenshot` | `qs ipc call screenshot last` | The newest screenshot in the editor (`edit <file>` for any image) |
| `screenRecord` | `qs ipc call screenRecord toggle` | Records the screen, with the system sound if it's on (`start`, `stop`, `sound <true\|false>`, `status`) |
| `sharePicker` | `qs ipc call sharePicker open <socket>` | The screen-share picker, for `scripts/share-picker` (to try it: `scripts/share-picker --preview`) |
| `panorama` | `qs ipc call panorama overview` | The panorama's overview (ALT + TAB opens it through `expose`); `close`, `go <id>`, `turn <±n>`, `pick`, `switching panorama\|hyprland\|off`, `transitions on\|off\|toggle`, `view panorama\|grid`, `state` |
| `edgeLine` | `qs ipc call edgeLine toggle` | The edge line (SUPER + \`); `open`, `close`, `tab <n>`, `panel <id>`, `minimal`, `setMinimal <bool>`, `place <edge> <0-1>`, `enable`, `disable`, `reset` |

### Example Hyprland keybindings

```ini
bind = $mod, A, exec, qs ipc call animePlayer toggle
bind = $mod, M, exec, qs ipc call mangaReader toggle
bind = $mod, N, exec, qs ipc call novelReader toggle
bind = $mod, C, exec, qs ipc call controlCenter changeVisible
bind = $mod SHIFT, V, exec, qs ipc call clipboardManager changeVisible
bind = $mod, P, exec, qs ipc call powerMenu toggle
bind = $mod, I, exec, qs ipc call aikiraChat changeVisible
```

The same in niri's `config.kdl`:

```kdl
binds {
    Mod+C { spawn "qs" "ipc" "call" "controlCenter" "changeVisible"; }
}
```

And in Umbriel's `config.toml` (a bind there repeats while its key is held, unless told not to):

```toml
[keybinds]
"Mod+C" = { action = "spawn qs ipc call controlCenter changeVisible", repeat = false }
```

### Edge hover triggers (no keybind needed)

| Edge | Zone | Action |
|---|---|---|
| Left | 2 px wide, bottom 600 px | Opens Launcher (on hover by default) |
| Right | 2 px wide, bottom 500 px | Opens the GitHub contributions popout (on hover by default) |
| Bottom center | 2 px tall, 900 px wide | Opens the Notes drawer (on a click by default) |

Each opens on hover or on a click as set in the Customizer (chapter I); where the bar lies on that edge, its strip opens on a click either way.

### How lazy loading works (`shell.qml`)

Each panel uses a `Loader` with `active: false` by default so it costs nothing until first opened:

1. IPC fires → if `active` is `false`, sets `active = true` then makes the item visible
2. If already active → toggles visibility
3. When closed, a 600 ms timer sets `active = false`, fully unloading the component

```
Anime   → animeLoader   (anchors: left, top, bottom)
Manga   → mangaLoader   (anchors: left, top, bottom)
Novel   → novelLoader   (anchors: right, top, bottom)
Aikira  → aikiraLoader  (centered)
Ollama  → chatLoader    (centered)
```

---

## Hardcoded Paths

| File | Line(s) | Hardcoded path | What to change |
|---|---|---|---|
| `services/ReaderEnv.qml` | 10–12 | `~/ani-env`, `~/.venv/manga`, `~/novel-env` | Anime/manga/novel Python venvs |
| `services/Anime.qml` | 39–40 | `~/.local/share/quickshell/anime_library.json` | Anime library file |
| `services/Manga.qml` | 47–48 | `~/.local/share/quickshell/manga_library.json` | Manga library file |
| `services/Novel.qml` | 59–60 | `~/.local/share/quickshell/new_novel_library.json` | Novel library file |
| `scripts/manga_server.py` | 48–50 | `~/.local/share/quickshell-manga` | Manga data/downloads dir |
| `aikira/Api.qml` | 8 | `http://127.0.0.1:7842/api/v1` | Aikira backend port |
| `aikira/Aikira.qml` | 97 | `~/.config/quickshell/scripts/aikira/aikira-stream.py` | Aikira stream script |
| `scripts/screenshot`, `services/Screenshot.qml` | 16, 24 | `~/Pictures/screenshots` | Screenshot folder (or set `SCREENSHOT_DIR`) |
| `scripts/screenrecord` | 24 | `~/Videos/recordings` | Recordings folder (or set `RECORDING_DIR`) |
| `hypr/xdph.conf`, `xdg-desktop-portal-umbriel/config.toml` | 6, 4 | `~/.config/quickshell/scripts/share-picker` | Where the portal finds the screen-share picker |

---

## Standalone Packages

The anime/manga/novel readers and the wallpaper picker can also run on their own, without the rest of this config, for people who only want those. `packaging/export.sh` builds each one as a separate Quickshell config:

```sh
packaging/export.sh readers [OUT_DIR]      # default ~/quickshell-readers
packaging/export.sh wallpapers [OUT_DIR]   # default ~/quickshell-wallpapers
```

A package keeps this config's folder layout, so its QML files are copied unchanged. On top go `packaging/common/overlay/` and `packaging/<package>/overlay/`: a standalone `shell.qml`, an `install.sh` and README, and small stand-ins for the rice-only parts (desktop themes, backend paths, settings). The script stops if an exported file uses a component that wasn't copied, so a new dependency can't slip out unnoticed. `OUT_DIR` can be the package's own git checkout: everything but `.git` is replaced on each export.

The packages are called **qs-novelmangareader** and **qs-wallpaperpicker**. Their `install.sh` installs the system packages and fonts they need (pacman, apt or dnf), puts the package in `~/.config/<name>`, and puts a `<name>` command on `PATH` (`~/.local/bin`, or `/usr/local/bin` after asking when `~/.local/bin` isn't on `PATH`, which is the default on Arch and in fish) (`qs-wallpaperpicker toggle`, `qs-novelmangareader manga`, …). They run with `qs -p` rather than `qs -c`, because Quickshell ignores every folder under `~/.config/quickshell/` once a `shell.qml` sits there, so they work next to any existing Quickshell config without touching it.


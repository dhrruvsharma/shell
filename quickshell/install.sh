#!/usr/bin/env bash
# Installer for this Quickshell config (Arch Linux + Hyprland, niri or Umbriel).
#
#   ./install.sh                 install packages, link config, set up helpers
#   ./install.sh --copy          copy the config instead of symlinking it
#   ./install.sh --no-deps       skip package installation
#   ./install.sh --extras        also install optional tools (ollama, gh, go)
#                                and the Python venvs for anime/manga/novel
#   ./install.sh --no-hypr       don't add the Quickshell keybinds/blur/animations/scale
#                                to ~/.config/hypr
#   ./install.sh --no-niri       don't add the Quickshell keybinds and colours to
#                                ~/.config/niri
#   ./install.sh --no-umbriel    don't add the Quickshell keybinds and colours to
#                                ~/.config/umbriel
#   ./install.sh --compositor C  hyprland, niri or umbriel, several with commas, or
#                                all: which to install and set up (otherwise those
#                                already installed, or Hyprland)
#   ./install.sh --github USER   GitHub username for the contributions widget
#                                (asked interactively otherwise; blank disables it)
#   ./install.sh --yes           don't prompt for confirmation
#   ./install.sh --update        pull the latest changes and redo the setup steps
#                                they need, keeping your settings (combines with
#                                --no-deps, --no-hypr, --no-niri, --no-umbriel,
#                                --extras, --yes)
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
TARGET="$CONFIG_HOME/quickshell"
BIN_DIR="$HOME/.local/bin"

MODE=link
DEPS=1
EXTRAS=0
ASSUME_YES=0
HYPR=1
NIRI=1
UMBRIEL=1
COMPOSITOR=
GITHUB_USER=
UPDATE=0
FINISH_FROM=
ORIG_ARGS=("$@")

PACMAN_PKGS=(
    qt6-5compat qt6-imageformats qt6-multimedia qt6-multimedia-ffmpeg
    pipewire wireplumber libpulse networkmanager bluez bluez-utils
    brightnessctl playerctl cava cliphist wl-clipboard grim slurp wf-recorder power-profiles-daemon
    matugen libnotify pacman-contrib jq curl lm_sensors python python-gobject mpv kitty
    ttf-jetbrains-mono-nerd ttf-iosevka-nerd ttf-cascadia-code-nerd ttf-nerd-fonts-symbols
    noto-fonts noto-fonts-cjk noto-fonts-emoji ttf-dejavu adwaita-fonts
)
# The compositors, with what the shell uses on each (the night light).
HYPR_PKGS=(hyprland hyprsunset)
NIRI_PKGS=(niri gammastep xwayland-satellite xdg-desktop-portal-gnome)
UMBRIEL_PKGS=(umbriel gammastep xdg-desktop-portal-gtk)
EXTRA_PKGS=(ollama github-cli go)

# Type for the Art Deco, Cathedral, Broadsheet, Wasteland, Observatory,
# Abyss, Devaloka, Siege and Grimoire desktop themes (Google Fonts, OFL/Apache),
# fetched into ~/.local/share/fonts when missing.
THEME_FONTS=(
    ofl/limelight/Limelight-Regular.ttf
    ofl/poiretone/PoiretOne-Regular.ttf
    "ofl/josefinsans/JosefinSans[wght].ttf"
    "ofl/josefinsans/JosefinSans-Italic[wght].ttf"
    ofl/unifrakturmaguntia/UnifrakturMaguntia-Book.ttf
    "ofl/grenzegotisch/GrenzeGotisch[wght].ttf"
    "ofl/cinzel/Cinzel[wght].ttf"
    "ofl/alegreya/Alegreya[wght].ttf"
    "ofl/alegreya/Alegreya-Italic[wght].ttf"
    "ofl/playfairdisplay/PlayfairDisplay[wght].ttf"
    "ofl/playfairdisplay/PlayfairDisplay-Italic[wght].ttf"
    ofl/oldstandardtt/OldStandard-{Regular,Bold,Italic}.ttf
    ofl/anton/Anton-Regular.ttf
    ofl/stardosstencil/StardosStencil-{Regular,Bold}.ttf
    "ofl/bigshouldersstencil/BigShouldersStencil[opsz,wght].ttf"
    ofl/barlowcondensed/BarlowCondensed-{Regular,Medium,SemiBold,Bold}.ttf
    ofl/barlowsemicondensed/BarlowSemiCondensed-{Regular,Medium,SemiBold,Bold,Italic}.ttf
    apache/specialelite/SpecialElite-Regular.ttf
    ofl/imfellenglish/IMFeEN{rm,it}28P.ttf
    ofl/imfellenglishsc/IMFeENsc28P.ttf
    "ofl/ebgaramond/EBGaramond[wght].ttf"
    "ofl/ebgaramond/EBGaramond-Italic[wght].ttf"
    ofl/marcellussc/MarcellusSC-Regular.ttf
    ofl/michroma/Michroma-Regular.ttf
    ofl/b612/B612-{Regular,Bold,Italic}.ttf
    ofl/b612mono/B612Mono-{Regular,Bold}.ttf
    "ofl/eczar/Eczar[wght].ttf"
    ofl/tirodevanagarisanskrit/TiroDevanagariSanskrit-{Regular,Italic}.ttf
    ofl/germaniaone/GermaniaOne-Regular.ttf
    "ofl/texturina/Texturina[opsz,wght].ttf"
    "ofl/texturina/Texturina-Italic[opsz,wght].ttf"
    ofl/mashanzheng/MaShanZheng-Regular.ttf
    ofl/yujisyuku/YujiSyuku-Regular.ttf
    ofl/zenoldmincho/ZenOldMincho-{Regular,Bold}.ttf
    ofl/zenantique/ZenAntique-Regular.ttf
    ofl/yujiboku/YujiBoku-Regular.ttf
    ofl/pirataone/PirataOne-Regular.ttf
    ofl/metamorphous/Metamorphous-Regular.ttf
    ofl/spectral/Spectral-{Light,Regular,Italic,Medium,SemiBold,Bold}.ttf
    ofl/spectralsc/SpectralSC-{Regular,Medium,SemiBold}.ttf
    "ofl/orbitron/Orbitron[wght].ttf"
    "ofl/rubik/Rubik[wght].ttf"
    "ofl/rubik/Rubik-Italic[wght].ttf"
)
# Icon font, fetched straight from Google so no AUR helper is needed; skipped
# when the family is already installed (e.g. ttf-material-symbols-variable-git).
SYMBOLS_FONT=https://raw.githubusercontent.com/google/material-design-icons/master/variablefont/MaterialSymbolsRounded%5BFILL,GRAD,opsz,wght%5D.ttf

# venv path : pip packages (the paths are set in services/ReaderEnv.qml)
VENVS=(
    "$HOME/ani-env:flask requests"
    "$HOME/.venv/manga:curl_cffi requests"
    "$HOME/novel-env:curl_cffi requests"
)

info() { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

confirm() {
    ((ASSUME_YES)) && return 0
    read -rp "$1 [y/N] " reply
    [[ $reply =~ ^([Yy]|[Yy][Ee][Ss])$ ]]
}

cancelled() { warn "Cancelled, nothing was changed (answer y to proceed, or pass --yes)"; exit 1; }

usage() { sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'; exit 0; }

while (($#)); do
    case $1 in
        --copy)    MODE=copy ;;
        --no-deps) DEPS=0 ;;
        --extras)  EXTRAS=1 ;;
        --no-hypr) HYPR=0 ;;
        --no-niri) NIRI=0 ;;
        --no-umbriel) UMBRIEL=0 ;;
        --compositor) COMPOSITOR=${2-}; shift ;;
        --github)  GITHUB_USER=${2-}; shift ;;
        -y|--yes)  ASSUME_YES=1 ;;
        --update)  UPDATE=1 ;;
        # Internal: the updated script, run by the old one after pulling.
        --finish-update) FINISH_FROM=${2-}; shift ;;
        -h|--help) usage ;;
        *) die "unknown option: $1" ;;
    esac
    shift
done

[[ $EUID -eq 0 ]] && die "run as your normal user, not root"

# Which compositors to set up: the ones asked for, else the ones there are,
# else Hyprland.
ON_HYPR=0
ON_NIRI=0
ON_UMBRIEL=0
for c in ${COMPOSITOR//,/ }; do
    case ${c,,} in
        hyprland|hypr) ON_HYPR=1 ;;
        niri) ON_NIRI=1 ;;
        umbriel) ON_UMBRIEL=1 ;;
        both) ON_HYPR=1 ON_NIRI=1 ;;
        all) ON_HYPR=1 ON_NIRI=1 ON_UMBRIEL=1 ;;
        *) die "--compositor takes hyprland, niri or umbriel, several with commas, or all" ;;
    esac
done
if ! ((ON_HYPR || ON_NIRI || ON_UMBRIEL)); then
    if command -v Hyprland >/dev/null; then ON_HYPR=1; fi
    if command -v niri >/dev/null; then ON_NIRI=1; fi
    if command -v umbriel >/dev/null; then ON_UMBRIEL=1; fi
    ((ON_HYPR || ON_NIRI || ON_UMBRIEL)) || ON_HYPR=1
fi

install_packages() {
    command -v pacman >/dev/null || die "pacman not found; this installer targets Arch Linux"

    local pkgs=("${PACMAN_PKGS[@]}")
    ((ON_HYPR)) && pkgs+=("${HYPR_PKGS[@]}")
    ((ON_NIRI)) && pkgs+=("${NIRI_PKGS[@]}")
    ((ON_UMBRIEL)) && pkgs+=("${UMBRIEL_PKGS[@]}")
    ((EXTRAS)) && pkgs+=("${EXTRA_PKGS[@]}")
    # quickshell and quickshell-git conflict; keep whichever is already installed
    command -v qs >/dev/null || pkgs+=(quickshell)

    info "Installing repo packages"
    sudo pacman -S --needed "${pkgs[@]}"
}

install_theme_fonts() {
    local dir="$HOME/.local/share/fonts/quickshell-themes"
    local base=https://raw.githubusercontent.com/google/fonts/main
    local f name url fetched=0
    mkdir -p "$dir"
    for f in "${THEME_FONTS[@]}"; do
        name=${f##*/}
        [[ -s $dir/$name ]] && continue
        url=${f//\[/%5B}
        url=${url//\]/%5D}
        info "Fetching font $name"
        if curl -fsSL -o "$dir/$name" "$base/$url"; then
            fetched=1
        else
            rm -f "$dir/$name"
            warn "couldn't fetch $name; the desktop themes that use it fall back to other type"
        fi
    done
    name=MaterialSymbolsRounded.ttf
    if ! fc-list -q 'Material Symbols Rounded' && [[ ! -s $dir/$name ]]; then
        info "Fetching font Material Symbols Rounded"
        if curl -fsSL -o "$dir/$name" "$SYMBOLS_FONT"; then
            fetched=1
        else
            rm -f "$dir/$name"
            warn "couldn't fetch Material Symbols Rounded; icons will show as boxes"
        fi
    fi
    ((fetched)) && fc-cache -f "$dir" >/dev/null
    return 0
}

install_config() {
    if [[ $SRC_DIR == "$(realpath -m "$TARGET")" ]]; then
        info "Config already lives at $TARGET"
        return
    fi

    if [[ -e $TARGET || -L $TARGET ]]; then
        local backup
        backup="$TARGET.bak-$(date +%Y%m%d-%H%M%S)"
        info "Backing up existing $TARGET -> $backup"
        mv "$TARGET" "$backup"
    fi

    mkdir -p "$CONFIG_HOME"
    if [[ $MODE == link ]]; then
        info "Symlinking $SRC_DIR -> $TARGET"
        ln -s "$SRC_DIR" "$TARGET"
    else
        info "Copying $SRC_DIR -> $TARGET"
        cp -a "$SRC_DIR" "$TARGET"
        # The revision copied, so --update can tell your edits from ours.
        git -C "$SRC_DIR" rev-parse HEAD >"$TARGET/.installed-rev" 2>/dev/null || true
    fi
}

install_helpers() {
    info "Creating data directories"
    mkdir -p "$HOME/Pictures/wallpapers" "$HOME/Pictures/avatars" \
        "$HOME/Pictures/Screenshots" "$HOME/Videos/recordings" \
        "$HOME/.cache/quickshell" "$HOME/.local/share/quickshell" "$BIN_DIR"

    seed_state
    seed_dotfiles

    info "Linking setwall -> $BIN_DIR/setwall"
    ln -sf "$TARGET/scripts/setwall" "$BIN_DIR/setwall"
    [[ :$PATH: == *":$BIN_DIR:"* ]] || warn "$BIN_DIR is not on your PATH"

    local mg_dir="$CONFIG_HOME/matugen"
    mkdir -p "$mg_dir/templates"
    if [[ ! -e $mg_dir/templates/quickshell.json.hbs ]]; then
        info "Installing matugen template"
        cp "$TARGET/scripts/matugen/quickshell.json.hbs" "$mg_dir/templates/"
    fi
    register_matugen_template quickshell \
        "~/.config/matugen/templates/quickshell.json.hbs" "~/.config/quickshell/colors/Colors.json"
}

# The shell's runtime state (bar layout, desktop theme, widgets, colours, …)
# isn't tracked: each install keeps its own, starting from defaults/.
seed_state() {
    local src rel
    while IFS= read -r -d '' src; do
        rel=${src#"$TARGET/defaults/"}
        [[ -e $TARGET/$rel ]] && continue
        info "Creating $rel from defaults/"
        mkdir -p "$(dirname "$TARGET/$rel")"
        cp "$src" "$TARGET/$rel"
        # It's for your Spotify cookie: only yours to read
        if [[ $rel == lyrics.json ]]; then chmod 600 "$TARGET/$rel"; fi
    done < <(find "$TARGET/defaults" -type f -print0)
}

# Files outside quickshell/ that each install owns: hyprland.lua, niri's
# config.kdl, Umbriel's config.toml, the portals' configs and the colour files
# matugen writes. Created from the repo's dotfiles-defaults/ when missing,
# never touched again (git ignores them).
seed_dotfiles() {
    local base src rel
    base=$(realpath -m "$SRC_DIR/../dotfiles-defaults")
    [[ -d $base ]] || return 0
    while IFS= read -r -d '' src; do
        rel=${src#"$base/"}
        [[ -e $CONFIG_HOME/$rel ]] && continue
        if [[ $rel == hypr/* ]]; then
            ((HYPR && ON_HYPR)) || continue
            # Hyprland prefers hyprland.lua, so a new one would hide your hyprland.conf
            [[ $rel == hypr/hyprland.lua && -e $CONFIG_HOME/hypr/hyprland.conf ]] && continue
        fi
        if [[ $rel == niri/* ]]; then
            ((NIRI && ON_NIRI)) || continue
        fi
        if [[ $rel == umbriel/* || $rel == xdg-desktop-portal-umbriel/* ]]; then
            ((UMBRIEL && ON_UMBRIEL)) || continue
        fi
        info "Creating $CONFIG_HOME/$rel from dotfiles-defaults/"
        mkdir -p "$(dirname "$CONFIG_HOME/$rel")"
        cp "$src" "$CONFIG_HOME/$rel"
    done < <(find "$base" -type f -print0)
}

register_matugen_template() {
    local name=$1 input=$2 output=$3
    local mg_conf="$CONFIG_HOME/matugen/config.toml"
    # matugen 4 refuses a config without a [config] table ("missing field
    # `config`"), even for --dry-run, which leaves the picker's cards grey
    # and every wallpaper change uncoloured.
    if ! grep -qs '^\[config\]' "$mg_conf"; then
        info "Adding the [config] table matugen needs to $mg_conf"
        printf '\n[config]\n' >>"$mg_conf"
    fi
    grep -qs "^\[templates\.$name\]" "$mg_conf" && return
    info "Registering matugen template $name"
    printf '\n[templates.%s]\ninput_path  = "%s"\noutput_path = "%s"\n' \
        "$name" "$input" "$output" >>"$mg_conf"
}

# hypr/quickshell.lua (next to quickshell/ in the dotfiles repo) holds only what
# the shell needs: keybinds, blur, animations and scale. It is added to the
# user's own hyprland.lua with require("quickshell"); nothing else is touched.
install_hypr() {
    local src dst="$CONFIG_HOME/hypr"
    src=$(realpath -m "$SRC_DIR/../hypr/quickshell.lua")
    if [[ ! -f $src ]]; then
        warn "the dotfiles repo is missing its hypr/quickshell.lua template ($src);"
        warn "skipping Hyprland setup"
        return
    fi
    if [[ $src == "$(realpath -m "$dst/quickshell.lua")" ]]; then
        info "Hyprland already uses $src"
        return
    fi
    if [[ ! -f $dst/hyprland.lua ]]; then
        # Creating hyprland.lua would make Hyprland ignore an existing hyprland.conf
        warn "no $dst/hyprland.lua found; add the keybinds, blur, animations and scale"
        warn "from $src to your Hyprland config yourself"
        return
    fi
    confirm "Add Quickshell keybinds, blur, animations and scale to $dst/hyprland.lua?" || return 0

    if [[ -f $dst/quickshell.lua ]] && ! cmp -s "$src" "$dst/quickshell.lua"; then
        local backup
        backup="$dst/quickshell.lua.bak-$(date +%Y%m%d-%H%M%S)"
        info "Backing up existing $dst/quickshell.lua -> $backup"
        mv "$dst/quickshell.lua" "$backup"
    fi
    info "Copying quickshell.lua -> $dst"
    cp "$src" "$dst/"
    if ! grep -qs 'require("quickshell")' "$dst/hyprland.lua"; then
        info "Adding require(\"quickshell\") to $dst/hyprland.lua"
        printf '\n-- Quickshell keybinds, blur, animations and scale\nrequire("quickshell")\n' >>"$dst/hyprland.lua"
    fi

    if command -v Hyprland >/dev/null; then
        Hyprland --verify-config -c "$dst/hyprland.lua" 2>&1 | grep -q '^config ok' ||
            warn "Hyprland reports errors; check with: Hyprland --verify-config -c $dst/hyprland.lua"
    fi
    grep -qsE '"qs"' "$dst/hyprland.lua" ||
        warn "$dst/hyprland.lua doesn't seem to autostart the shell; see the next steps below"
}

# The same for niri: niri/quickshell.kdl (keybinds, and the colours matugen
# writes) next to the user's config.kdl, included at its end.
install_niri() {
    local src dst="$CONFIG_HOME/niri" tpl
    src=$(realpath -m "$SRC_DIR/../niri/quickshell.kdl")
    if [[ ! -f $src ]]; then
        warn "the dotfiles repo is missing its niri/quickshell.kdl template ($src);"
        warn "skipping niri setup"
        return
    fi
    if [[ ! -f $dst/config.kdl ]]; then
        warn "no $dst/config.kdl found; start niri once, or include $src from your config yourself"
        return
    fi
    if [[ $src != "$(realpath -m "$dst/quickshell.kdl")" ]]; then
        confirm "Add Quickshell keybinds and colours to $dst/config.kdl?" || return 0
        if [[ -f $dst/quickshell.kdl ]] && ! cmp -s "$src" "$dst/quickshell.kdl"; then
            local backup
            backup="$dst/quickshell.kdl.bak-$(date +%Y%m%d-%H%M%S)"
            info "Backing up existing $dst/quickshell.kdl -> $backup"
            mv "$dst/quickshell.kdl" "$backup"
        fi
        info "Copying quickshell.kdl -> $dst"
        cp "$src" "$dst/"
    fi
    if ! grep -qsE '^\s*include .*"(\./)?quickshell\.kdl"' "$dst/config.kdl"; then
        info "Including quickshell.kdl in $dst/config.kdl"
        printf '\n// Quickshell keybinds, and the wallpaper'"'"'s colours\ninclude "quickshell.kdl"\n' >>"$dst/config.kdl"
    fi

    tpl=$(realpath -m "$SRC_DIR/../matugen/templates/niri.kdl")
    if [[ -f $tpl ]]; then
        [[ -e $CONFIG_HOME/matugen/templates/niri.kdl ]] || cp "$tpl" "$CONFIG_HOME/matugen/templates/"
        register_matugen_template niri \
            "~/.config/matugen/templates/niri.kdl" "~/.config/niri/colors.kdl"
    fi

    if command -v niri >/dev/null; then
        niri validate -c "$dst/config.kdl" >/dev/null 2>&1 ||
            warn "niri reports errors; check with: niri validate"
    fi
    grep -qsE '^\s*spawn.*(\bqs\b|quickshell)' "$dst/config.kdl" ||
        warn "$dst/config.kdl doesn't seem to autostart the shell; see the next steps below"
}

# The same for Umbriel: umbriel/quickshell.toml (keybinds, the colours matugen
# writes, the focused window's border) and its shader next to the user's
# config.toml, which includes it. A key bound in both is config.toml's.
install_umbriel() {
    local src dst="$CONFIG_HOME/umbriel" tpl f backup
    src=$(realpath -m "$SRC_DIR/../umbriel")
    if [[ ! -f $src/quickshell.toml ]]; then
        warn "the dotfiles repo is missing its umbriel/quickshell.toml template ($src);"
        warn "skipping Umbriel setup"
        return
    fi
    if [[ ! -f $dst/config.toml ]]; then
        warn "no $dst/config.toml found; copy /usr/share/umbriel/config.toml there first,"
        warn "or include $src/quickshell.toml from your config yourself"
        return
    fi
    if [[ $src != "$(realpath -m "$dst")" ]]; then
        confirm "Add Quickshell keybinds and colours to $dst/config.toml?" || return 0
        for f in quickshell.toml border.glsl; do
            if [[ -f $dst/$f ]] && ! cmp -s "$src/$f" "$dst/$f"; then
                backup="$dst/$f.bak-$(date +%Y%m%d-%H%M%S)"
                info "Backing up existing $dst/$f -> $backup"
                mv "$dst/$f" "$backup"
            fi
            info "Copying $f -> $dst"
            cp "$src/$f" "$dst/"
        done
    fi
    include_in_umbriel "$dst/config.toml" ||
        warn "couldn't add quickshell.toml to $dst/config.toml; put it in the files of its [include] yourself"

    tpl=$(realpath -m "$SRC_DIR/../matugen/templates/umbriel.toml")
    if [[ -f $tpl ]]; then
        [[ -e $CONFIG_HOME/matugen/templates/umbriel.toml ]] || cp "$tpl" "$CONFIG_HOME/matugen/templates/"
        register_matugen_template umbriel \
            "~/.config/matugen/templates/umbriel.toml" "~/.config/umbriel/colors.toml"
    fi

    if command -v umbriel >/dev/null; then
        umbriel config validate -c "$dst/config.toml" >/dev/null 2>&1 ||
            warn "Umbriel reports errors; check with: umbriel config validate"
    fi
    python3 - "$dst/config.toml" 2>/dev/null <<'PY' || warn "$dst/config.toml doesn't seem to autostart the shell; see the next steps below"
import re, sys, tomllib
programs = tomllib.load(open(sys.argv[1], "rb")).get("general", {}).get("autostart", [])
sys.exit(not any(re.search(r"\bqs\b|\bquickshell\b", str(p)) for p in programs))
PY
}

# Puts quickshell.toml in the files of config.toml's [include], unless it's
# there. Fails, writing nothing, when it can't see how.
include_in_umbriel() {
    python3 - "$1" <<'PY'
import re, sys, tomllib
path, name = sys.argv[1], "quickshell.toml"
text = open(path, encoding="utf-8").read()
try:
    config = tomllib.loads(text)
except tomllib.TOMLDecodeError as e:
    sys.exit(f"{path}: {e}")
files = config.get("include", {}).get("files", [])
if any(f.removeprefix("./") == name for f in files):
    sys.exit(0)
table = re.search(r"(?m)^[ \t]*\[[ \t]*include[ \t]*\][^\n]*(\n|$)", text)
if not table and not files:
    new = text.rstrip("\n") + "\n\n# Quickshell keybinds, and the wallpaper's colours\n"
    new += f'[include]\nfiles = ["{name}"]\n'
elif "files" not in config["include"]:
    new = text[:table.end()] + f'files = ["{name}"]\n' + text[table.end():]
else:
    key = re.compile(r"(?m)^([ \t]*files[ \t]*=[ \t]*\[)").search(text, table.end() if table else len(text))
    if not key:
        sys.exit(1)
    new = text[:key.end()] + f'"{name}"' + (", " if files else "") + text[key.end():]
# Only that may have changed.
config.setdefault("include", {})["files"] = [name, *files]
try:
    if tomllib.loads(new) != config:
        sys.exit(1)
except tomllib.TOMLDecodeError:
    sys.exit(1)
with open(path, "w", encoding="utf-8") as f:
    f.write(new)
print(f"\033[1;34m::\033[0m Included {name} in {path}")
PY
}

install_ipc_commands() {
    info "Collecting IPC commands for the notes drawer"
    python3 "$TARGET/scripts/gen-ipc-commands.py"
}

configure_github() {
    local file="$HOME/.local/share/quickshell/github.json"
    local user=$GITHUB_USER

    if [[ -z $user && -e $file ]]; then
        info "GitHub widget already configured in $file"
        return
    fi
    if [[ -z $user ]] && ! ((ASSUME_YES)); then
        read -rp "GitHub username for the contributions widget (blank to disable): " user
    fi
    [[ -z $user || $user =~ ^[A-Za-z0-9-]+$ ]] || die "invalid GitHub username: $user"

    info "GitHub widget: ${user:-disabled}"
    printf '{\n    "username": "%s"\n}\n' "$user" >"$file"
}

check_scale() {
    command -v jq >/dev/null || return 0
    local scaled
    if [[ -n ${NIRI_SOCKET-} ]]; then
        scaled=$(niri msg -j outputs 2>/dev/null | jq -r '.[] | select(.logical and .logical.scale != 1) | "\(.name) (\(.logical.scale)x)"') || return 0
        [[ -z $scaled ]] && return
        warn "monitor scale is not 1 on: $scaled"
        warn "panels are sized for scale 1 and will look larger; set \`scale 1\` in that output's section"
        warn "of $CONFIG_HOME/niri/config.kdl"
        return
    fi
    if [[ -n ${UMBRIEL_SOCKET-} ]]; then
        scaled=$(umbriel outputs --json 2>/dev/null | jq -r '.[] | select(.enabled and .scale != 1) | "\(.name) (\(.scale)x)"') || return 0
        [[ -z $scaled ]] && return
        warn "monitor scale is not 1 on: $scaled"
        warn "panels are sized for scale 1 and will look larger; set \`scale = 1.0\` under that output's"
        warn "[output.NAME] in $CONFIG_HOME/umbriel/config.toml"
        return
    fi
    command -v hyprctl >/dev/null || return 0
    scaled=$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.scale != 1) | "\(.name) (\(.scale)x)"' 2>/dev/null) || return 0
    [[ -z $scaled ]] && return
    warn "monitor scale is not 1 on: $scaled"
    warn "panels are sized for scale 1 and will look larger; set it in your Hyprland monitor rule, e.g."
    warn "  monitor = , preferred, auto, 1"
}

install_venvs() {
    local entry dir pkgs
    for entry in "${VENVS[@]}"; do
        dir=${entry%%:*}
        pkgs=${entry#*:}
        info "Setting up venv $dir ($pkgs)"
        [[ -x $dir/bin/python3 ]] || python3 -m venv "$dir"
        # shellcheck disable=SC2086
        "$dir/bin/pip" install --quiet --upgrade $pkgs
    done
}

# ── Updating ─────────────────────────────────────────────────────────────────
#
# An update fast-forwards the checkout, keeping your local changes where the
# update doesn't touch them, then runs the *new* install.sh with
# --finish-update to redo whatever setup the new version needs. The shell's
# state files are gitignored now, but older checkouts still track them.

# Settings the shell writes at runtime: on an update, yours win.
is_settings_file() { [[ $1 == *.json || $1 == *.conf ]]; }

# Where the installed config lives relative to the checkout: "link" (it is the
# checkout), "copy" (a separate copy), or "none".
install_mode() {
    if [[ $(realpath -m "$TARGET") == "$SRC_DIR" ]]; then
        echo link
    elif [[ -d $TARGET && ! -L $TARGET ]]; then
        echo copy
    else
        echo none
    fi
}

# Fast-forwards the checkout to its upstream, keeping local changes to
# settings files. Prints the revision it started from.
pull_updates() {
    local repo
    repo=$(git -C "$SRC_DIR" rev-parse --show-toplevel 2>/dev/null) ||
        die "$SRC_DIR is not a git checkout; re-clone the repo to get updates"
    git -C "$repo" rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1 ||
        die "the current branch has no upstream to update from (git branch -u origin/<branch>)"

    info "Fetching updates" >&2
    git -C "$repo" fetch --quiet || die "git fetch failed"

    local old new
    old=$(git -C "$repo" rev-parse HEAD)
    new=$(git -C "$repo" rev-parse '@{u}')
    if git -C "$repo" merge-base --is-ancestor "$new" "$old"; then
        echo "$old"
        return
    fi
    git -C "$repo" merge-base --is-ancestor "$old" "$new" ||
        die "your branch has commits of its own; merge or rebase onto $(git -C "$repo" rev-parse --abbrev-ref '@{u}') yourself"

    # Local edits: settings are set aside and put back; other files only
    # survive if the update doesn't touch them. Files the update stops
    # tracking (now gitignored, e.g. hyprland.lua) stay yours.
    local -a changed incoming dropped blocked=()
    local f
    mapfile -t changed < <(git -C "$repo" diff --name-only HEAD)
    mapfile -t incoming < <(git -C "$repo" diff --name-only "$old" "$new")
    mapfile -t dropped < <(git -C "$repo" diff --name-only --no-renames --diff-filter=D "$old" "$new")
    for f in "${changed[@]}"; do
        is_settings_file "$f" && continue
        printf '%s\n' "${dropped[@]}" | grep -qxF -- "$f" && continue
        # Already the updated version (e.g. install.sh checked out by hand).
        git -C "$repo" diff --quiet "$new" -- "$f" 2>/dev/null && continue
        printf '%s\n' "${incoming[@]}" | grep -qxF -- "$f" && blocked+=("$f")
    done
    if ((${#blocked[@]})); then
        warn "you've edited files this update also changes:"
        printf '     %s\n' "${blocked[@]}" >&2
        die "commit or stash them (git -C $repo stash), then run --update again"
    fi

    local saved
    saved=$(mktemp -d)
    for f in "${changed[@]}" "${dropped[@]}"; do
        if [[ -e $repo/$f ]]; then
            mkdir -p "$saved/$(dirname "$f")"
            cp -a "$repo/$f" "$saved/$f"
        fi
    done
    ((${#changed[@]})) && git -C "$repo" checkout --quiet HEAD -- "${changed[@]}"

    local merged=1
    git -C "$repo" merge --ff-only --quiet "$new" || merged=0

    # Untracked now: put back the ones git ignores from here on (yours to keep).
    # Edited ones come back in the loop below anyway.
    for f in "${dropped[@]}"; do
        if ((merged)) && [[ -e $saved/$f && ! -e $repo/$f ]] && git -C "$repo" check-ignore -q -- "$f"; then
            mkdir -p "$repo/$(dirname "$f")"
            cp -a "$saved/$f" "$repo/$f"
        fi
    done

    # Put your versions back (also when the merge failed).
    for f in "${changed[@]}"; do
        if [[ -e $saved/$f ]]; then
            mkdir -p "$repo/$(dirname "$f")"
            cp -a "$saved/$f" "$repo/$f"
            # Worth a word only if it still differs from the update's version.
            if ((merged)) && ! git -C "$repo" diff --quiet HEAD -- "$f"; then
                warn "kept your $f (the update changed it too; compare: git -C $repo diff -- $f)"
            fi
        else
            rm -f "$repo/$f"
        fi
    done
    rm -rf "$saved"
    ((merged)) || die "couldn't fast-forward (see git's message above); nothing was changed"

    info "Updated $(git -C "$repo" rev-parse --short "$old") -> $(git -C "$repo" rev-parse --short "$new"):" >&2
    git -C "$repo" log --oneline --no-decorate "$old..$new" | head -n 15 | sed 's/^/     /' >&2
    echo "$old"
}

# Copy installs: brings the checkout's changes since `base` into $TARGET,
# leaving alone files you've changed there.
sync_copy() {
    local base=$1 status path dst
    while IFS=$'\t' read -r status path; do
        dst=$TARGET/$path
        # Yours if it differs from the version that was installed.
        if [[ -e $dst ]] && ! git -C "$SRC_DIR" cat-file blob "$base:./$path" 2>/dev/null | cmp -s - "$dst"; then
            if [[ $status == D ]] || is_settings_file "$path"; then
                warn "kept your $dst"
            else
                warn "kept your $dst; the new version is at $dst.new"
                cp -a "$SRC_DIR/$path" "$dst.new"
            fi
            continue
        fi
        if [[ $status == D ]]; then
            rm -f "$dst"
        else
            mkdir -p "$(dirname "$dst")"
            cp -a "$SRC_DIR/$path" "$dst"
        fi
    done < <(git -C "$SRC_DIR" diff --name-status --no-renames --relative "$base" HEAD -- .)
    git -C "$SRC_DIR" rev-parse HEAD >"$TARGET/.installed-rev"
}

# The second half of --update, run from the freshly pulled script.
finish_update() {
    local from=$1 mode
    mode=$(install_mode)
    [[ $mode == none ]] && die "no install found at $TARGET; run ./install.sh first"

    if [[ $mode == copy ]]; then
        local base=$from
        [[ -s $TARGET/.installed-rev ]] && base=$(<"$TARGET/.installed-rev")
        info "Updating the copy at $TARGET"
        sync_copy "$base"
    fi

    ((DEPS)) && install_packages
    ((DEPS)) && install_theme_fonts
    install_helpers
    if ((HYPR && ON_HYPR)) && ! git -C "$SRC_DIR" diff --quiet "$from" HEAD -- ../hypr/quickshell.lua; then
        info "hypr/quickshell.lua changed"
        install_hypr
    fi
    if ((NIRI && ON_NIRI)) && ! git -C "$SRC_DIR" diff --quiet "$from" HEAD -- ../niri/quickshell.kdl; then
        info "niri/quickshell.kdl changed"
        install_niri
    fi
    if ((UMBRIEL && ON_UMBRIEL)) && ! git -C "$SRC_DIR" diff --quiet "$from" HEAD -- ../umbriel; then
        info "umbriel/ changed"
        install_umbriel
    fi
    install_ipc_commands
    ((EXTRAS)) && install_venvs

    printf '\nUpdated. Quickshell reloads its config by itself; if anything looks off,\n'
    printf 'restart it with: qs kill; qs -d\n'
}

# One compound command, parsed whole before it runs: pulling rewrites this
# file, and bash would otherwise read on from the new one mid-way.
if [[ -n $FINISH_FROM ]]; then
    finish_update "$FINISH_FROM"
    exit
elif ((UPDATE)); then
    confirm "Update the Quickshell config in $SRC_DIR?" || cancelled
    from=$(pull_updates)
    if [[ $from == "$(git -C "$SRC_DIR" rev-parse HEAD)" ]]; then
        info "Already up to date"
        exit 0
    fi
    args=()
    for a in "${ORIG_ARGS[@]}"; do [[ $a == --update ]] || args+=("$a"); done
    exec "$SRC_DIR/install.sh" "${args[@]}" --finish-update "$from"
fi

cat <<EOF
Quickshell config installer
  source:  $SRC_DIR
  target:  $TARGET ($MODE)
  compositor: $( ((ON_HYPR)) && printf 'Hyprland ' ; ((ON_NIRI)) && printf 'niri ' ; ((ON_UMBRIEL)) && printf Umbriel )
  packages: $( ((DEPS)) && echo yes || echo skipped )
  extras:   $( ((EXTRAS)) && echo yes || echo no )
EOF
confirm "Proceed?" || cancelled

((DEPS)) && install_packages
((DEPS)) && install_theme_fonts
install_config
install_helpers
((HYPR && ON_HYPR)) && install_hypr
((NIRI && ON_NIRI)) && install_niri
((UMBRIEL && ON_UMBRIEL)) && install_umbriel
install_ipc_commands
configure_github
((EXTRAS)) && install_venvs
check_scale

printf '\nDone. Next steps:\n'
((ON_HYPR)) && cat <<EOF
  *  Make sure your Hyprland config autostarts the shell and clipboard history,
     e.g. inside hl.on("hyprland.start", function() ... end):
       hl.exec_cmd("wl-paste --watch cliphist store")
       hl.exec_cmd("qs")
     then log into Hyprland (or run: hyprctl reload). Quickshell keybinds, blur,
     animations and scale live in ~/.config/hypr/quickshell.lua.
EOF
((ON_NIRI)) && cat <<EOF
  *  Make sure your niri config autostarts the shell and clipboard history:
       spawn-sh-at-startup "wl-paste --watch cliphist store"
       spawn-at-startup "qs"
     then log into niri. Quickshell keybinds live in ~/.config/niri/quickshell.kdl.
EOF
((ON_UMBRIEL)) && cat <<EOF
  *  Make sure your Umbriel config autostarts the shell and clipboard history,
     under its [general]:
       autostart = ["wl-paste --watch cliphist store", "qs"]
     then log into Umbriel. Quickshell keybinds live in ~/.config/umbriel/quickshell.toml.
EOF
cat <<EOF
  *  Put a wallpaper in ~/Pictures/wallpapers and run: setwall <file>
     This sets the wallpaper and generates colours with matugen.
  *  After adding IPC handlers or binds, refresh the notes drawer's
     "IPC Toggle" list with: ~/.config/quickshell/scripts/gen-ipc-commands.py
  *  Change the GitHub widget's user later with:
       qs ipc call github setUser <name>     (empty string disables it)
EOF

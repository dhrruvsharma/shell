pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Parse the JSON file whenever it changes (after reload)
    readonly property var _wallpaperColors: {
        const text = colorsFile.text();
        if (!text || !text.trim()) return {};
        try {
            return JSON.parse(text);
        } catch (e) {
            console.warn("Failed to parse colors.json:", e);
            return {};
        }
    }


    // The original Matugen file is never written by the palette engine.
    readonly property var _paletteRegistry: _readObject(paletteFile.text())
    readonly property var _paletteSettings: _readObject(paletteSettingsFile.text())
    readonly property string paletteMode: ["theme", "hybrid"].includes(_paletteSettings.paletteMode)
        ? _paletteSettings.paletteMode : "original"
    readonly property string paletteTheme: typeof _paletteSettings.theme === "string" ? _paletteSettings.theme : ""
    readonly property var _paletteRoles: ["background", "error", "error_container", "inverse_on_surface", "inverse_primary", "inverse_surface", "on_background", "on_error", "on_error_container", "on_primary", "on_primary_container", "on_primary_fixed", "on_primary_fixed_variant", "on_secondary", "on_secondary_container", "on_secondary_fixed", "on_secondary_fixed_variant", "on_surface", "on_surface_variant", "on_tertiary", "on_tertiary_container", "on_tertiary_fixed", "on_tertiary_fixed_variant", "outline", "outline_variant", "primary", "primary_container", "primary_fixed", "primary_fixed_dim", "scrim", "secondary", "secondary_container", "secondary_fixed", "secondary_fixed_dim", "shadow", "source_color", "surface", "surface_bright", "surface_container", "surface_container_high", "surface_container_highest", "surface_container_low", "surface_container_lowest", "surface_dim", "surface_tint", "surface_variant", "tertiary", "tertiary_container", "tertiary_fixed", "tertiary_fixed_dim"]

    function _readObject(text) {
        try {
            const value = JSON.parse(text || "{}");
            return value && typeof value === "object" && !Array.isArray(value) ? value : {};
        } catch (e) {
            return {};
        }
    }

    function _validHex(value) {
        return typeof value === "string" && /^#[0-9a-f]{6}$/i.test(value);
    }

    function hasThemePalette(id) {
        if (!Object.prototype.hasOwnProperty.call(root._paletteRegistry, id))
            return false;
        const palette = root._paletteRegistry[id];
        return !!palette && root._paletteRoles.every(role => root._validHex(palette[role]));
    }

    // Relative luminance and contrast, not just HSL brightness.
    function _rgb(hex) {
        const n = parseInt(hex.slice(1), 16);
        return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
    }

    function _luminance(hex) {
        const c = root._rgb(hex).map(v => {
            const x = v / 255;
            return x <= 0.04045 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4);
        });
        return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
    }

    function _contrast(a, b) {
        const x = root._luminance(a), y = root._luminance(b);
        return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
    }

    function _mix(a, b, amount) {
        const x = root._rgb(a), y = root._rgb(b);
        return "#" + x.map((v, i) => {
            const part = Math.round(v + (y[i] - v) * amount).toString(16);
            return part.length === 1 ? "0" + part : part;
        }).join("");
    }

    function _readable(color, surface, minimum) {
        if (root._contrast(color, surface) >= minimum)
            return color;
        const endpoint = root._contrast("#ffffff", surface) >= root._contrast("#000000", surface)
            ? "#ffffff" : "#000000";
        for (let i = 1; i <= 100; i++) {
            const adjusted = root._mix(color, endpoint, i / 100);
            if (root._contrast(adjusted, surface) >= minimum)
                return adjusted;
        }
        return endpoint;
    }

    function _wallpaperRole(role, fallback) {
        const value = root._wallpaperColors[role];
        return root._validHex(value) ? value : fallback;
    }

    // Hybrid retains the hue of the wallpaper's Material accent families.
    // Dark themed surfaces stay fixed. A light-scheme wallpaper accent is
    // lightened only if it would be difficult to read on those surfaces.
    function _hybrid(palette) {
        const result = Object.assign({}, palette);
        for (const role of ["primary", "secondary", "tertiary"]) {
            const accent = root._readable(root._wallpaperRole(role, palette[role]),
                palette.surface_container_highest, 4.5);
            result[role] = accent;
            result["on_" + role] = root._readable(
                root._wallpaperRole("on_" + role, palette["on_" + role]), accent, 4.5);

            // Keep containers subdued rather than filling them with bright
            // wallpaper colours. All foreground/container roles remain paired.
            const container = root._mix(palette.surface_container, accent, 0.20);
            result[role + "_container"] = container;
            result["on_" + role + "_container"] = root._readable(accent, container, 4.5);

            const fixed = root._readable(root._wallpaperRole(role + "_fixed", accent),
                palette.surface_container_highest, 4.5);
            const dim = root._readable(root._wallpaperRole(role + "_fixed_dim", accent),
                palette.surface_container_highest, 4.5);
            result[role + "_fixed"] = fixed;
            result[role + "_fixed_dim"] = dim;
            for (const suffix of ["_fixed", "_fixed_variant"]) {
                const key = "on_" + role + suffix;
                const preferred = root._wallpaperRole(key, palette[key]);
                result[key] = root._contrast(preferred, fixed) >= 4.5
                    && root._contrast(preferred, dim) >= 4.5 ? preferred : "#000000";
            }
        }
        result.surface_tint = result.primary;
        result.source_color = root._wallpaperRole("source_color", result.primary);
        result.inverse_primary = root._readable(result.primary, palette.inverse_surface, 4.5);
        return result;
    }

    // Used for the current palette and by theme accent previews.
    // Unsupported themes and "No theme" fall back to the original scheme.
    function themePaletteFor(id) {
        if (root.paletteMode === "original" || !root.hasThemePalette(id))
            return null;
        const palette = root._paletteRegistry[id];
        return root.paletteMode === "hybrid" ? root._hybrid(palette) : palette;
    }

    readonly property var _colorsData: {
        const palette = root.themePaletteFor(root.paletteTheme);
        return palette ? Object.assign({}, root._wallpaperColors, palette) : root._wallpaperColors;
    }

    // Color properties – each bound to the parsed JSON with a fallback default
    property string background:                _colorsData.background                ?? "#141218"
    property string error:                     _colorsData.error                     ?? "#ffb4ab"
    property string error_container:           _colorsData.error_container           ?? "#93000a"
    property string inverse_on_surface:        _colorsData.inverse_on_surface        ?? "#322f35"
    property string inverse_primary:           _colorsData.inverse_primary           ?? "#65558f"
    property string inverse_surface:           _colorsData.inverse_surface           ?? "#e6e0e9"
    property string on_background:             _colorsData.on_background             ?? "#e6e0e9"
    property string on_error:                  _colorsData.on_error                  ?? "#690005"
    property string on_error_container:        _colorsData.on_error_container        ?? "#ffdad6"
    property string on_primary:                _colorsData.on_primary                ?? "#36265d"
    property string on_primary_container:      _colorsData.on_primary_container      ?? "#e9ddff"
    property string on_primary_fixed:          _colorsData.on_primary_fixed          ?? "#210f47"
    property string on_primary_fixed_variant:  _colorsData.on_primary_fixed_variant  ?? "#4d3d75"
    property string on_secondary:              _colorsData.on_secondary              ?? "#332d41"
    property string on_secondary_container:    _colorsData.on_secondary_container    ?? "#e8def8"
    property string on_secondary_fixed:        _colorsData.on_secondary_fixed        ?? "#1e192b"
    property string on_secondary_fixed_variant:_colorsData.on_secondary_fixed_variant?? "#4a4458"
    property string on_surface:                 _colorsData.on_surface                ?? "#e6e0e9"
    property string on_surface_variant:         _colorsData.on_surface_variant        ?? "#cac4cf"
    property string on_tertiary:                _colorsData.on_tertiary                ?? "#4a2532"
    property string on_tertiary_container:      _colorsData.on_tertiary_container      ?? "#ffd9e2"
    property string on_tertiary_fixed:          _colorsData.on_tertiary_fixed          ?? "#31101d"
    property string on_tertiary_fixed_variant:  _colorsData.on_tertiary_fixed_variant  ?? "#633b48"
    property string outline:                     _colorsData.outline                     ?? "#948f99"
    property string outline_variant:             _colorsData.outline_variant             ?? "#49454e"
    property string primary:                     _colorsData.primary                     ?? "#d0bcfe"
    property string primary_container:           _colorsData.primary_container           ?? "#4d3d75"
    property string primary_fixed:               _colorsData.primary_fixed               ?? "#e9ddff"
    property string primary_fixed_dim:           _colorsData.primary_fixed_dim           ?? "#d0bcfe"
    property string scrim:                        _colorsData.scrim                        ?? "#000000"
    property string secondary:                    _colorsData.secondary                    ?? "#ccc2db"
    property string secondary_container:          _colorsData.secondary_container          ?? "#4a4458"
    property string secondary_fixed:              _colorsData.secondary_fixed              ?? "#e8def8"
    property string secondary_fixed_dim:          _colorsData.secondary_fixed_dim          ?? "#ccc2db"
    property string shadow:                        _colorsData.shadow                        ?? "#000000"
    property string source_color:                  _colorsData.source_color                  ?? "#8a5cf6"
    property string surface:                       _colorsData.surface                       ?? "#141218"
    property string surface_bright:                _colorsData.surface_bright                ?? "#3b383e"
    property string surface_container:             _colorsData.surface_container             ?? "#211f24"
    property string surface_container_high:        _colorsData.surface_container_high        ?? "#2b292f"
    property string surface_container_highest:     _colorsData.surface_container_highest     ?? "#36343a"
    property string surface_container_low:         _colorsData.surface_container_low         ?? "#1d1b20"
    property string surface_container_lowest:      _colorsData.surface_container_lowest      ?? "#0f0d13"
    property string surface_dim:                   _colorsData.surface_dim                   ?? "#141218"
    property string surface_tint:                  _colorsData.surface_tint                  ?? "#d0bcfe"
    property string surface_variant:               _colorsData.surface_variant               ?? "#49454e"
    property string tertiary:                       _colorsData.tertiary                       ?? "#efb8c7"
    property string tertiary_container:             _colorsData.tertiary_container             ?? "#633b48"
    property string tertiary_fixed:                 _colorsData.tertiary_fixed                 ?? "#ffd9e2"
    property string tertiary_fixed_dim:             _colorsData.tertiary_fixed_dim             ?? "#efb8c7"

    // Semantic aliases used by the workspace disc (zesis-style naming)
    readonly property string accent:      primary
    readonly property string onAccent:    on_primary
    readonly property string surfaceHigh: surface_container_high
    readonly property string text:        on_surface
    readonly property string bg:          background

    // Return a copy of `base` with its alpha multiplied by `a` (0..1)
    function withAlpha(base, a) {
        const c = Qt.color(base)
        return Qt.rgba(c.r, c.g, c.b, c.a * a)
    }


    // Read the DesktopTheme preference independently so other rice instances
    // (including the themed lock screen) can use the same palette.
    Timer {
        id: palettePreferenceReload
        interval: 100
        onTriggered: paletteSettingsFile.reload()
    }

    FileView {
        id: paletteSettingsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/desktoptheme.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: palettePreferenceReload.restart()
    }

    Timer {
        id: paletteRegistryReload
        interval: 100
        onTriggered: paletteFile.reload()
    }

    FileView {
        id: paletteFile
        path: Quickshell.env("HOME") + "/.config/quickshell/colors/ThemePalettes.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: paletteRegistryReload.restart()
    }

    // Timer to debounce reloads and avoid multiple rapid updates
    Timer {
        id: reloadTimer
        interval: 100
        onTriggered: colorsFile.reload()
    }

    // File viewer – watches for changes and triggers a debounced reload
    FileView {
        id: colorsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/colors/Colors.json"
        watchChanges: true
        onFileChanged: reloadTimer.restart()
    }
}
<div align="center">

<img src="docs/assets/nirvana-logo.svg" width="160" alt="Nirvana Shell logo">

# Nirvana Shell

### Where art meets freedom.

An artistic, customizable Wayland desktop shell powered by Quickshell.

![Status](https://img.shields.io/badge/status-development_preview-orange)
![Wayland](https://img.shields.io/badge/Wayland-desktop-blue)
![License](https://img.shields.io/badge/license-GPL--3.0--or--later-green)

</div>

## About

Nirvana Shell is an independent open-source fork of
[Dhrruv Sharma's shell](https://github.com/dhrruvsharma/shell).

It builds upon the original project's artistic desktop experience,
with a focus on multi-monitor usability, customization, portability
and distinctive visual themes.

## Features

- Multi-monitor bars and desktop frames.
- Monitor-aware workspace switcher and application launcher.
- Preferred home display with automatic hotplug fallback.
- Adaptive and configurable screen-edge triggers.
- Monitor-aware settings and supported bar popups.
- Shared home-display behavior for Edge Line and Companion.
- Expanded customization Book with a dedicated multi-monitor chapter.
- Clipboard history integration in the isolated test environment.
- Notepad and configurable right-edge actions.
- Weather panel and additional palette customization.

## Kerala Monsoon

Nirvana Shell's first original theme, inspired by the tropical
landscapes and monsoon rains of Kerala.

- Nature-inspired color palette.
- Translucent glass bar.
- Refractive water droplets.
- Painterly monsoon landscape inside the launcher dial.
- Coconut-leaf selection pointer.

The lock screen and remaining session visuals are under development.

## Development Status

Nirvana Shell is currently a development preview, not a stable release.

Initial testing has focused on an isolated Quickshell session
running on Omarchy with Hyprland.

### Compatibility and limitations

- Niri and NixOS require further validation.
- Lock, suspend and session integration require further testing.
- Several system-management features remain disabled to avoid
  conflicts with the existing Omarchy environment.
- Clipboard history collection currently requires the isolated
  test environment.
- The original Workspace Disc is preserved but disabled.
- Edge Line and Companion use a shared home display.
- Wallhaven API keys are configured individually by users.

General-purpose installation instructions will be published
after portability and integration testing.

## Roadmap

- Complete Kerala Monsoon.
- Introduce configurable compatibility profiles.
- Validate Niri and NixOS support.
- Improve installation and dependency management.
- Develop additional original desktop themes.
- Publish the first official alpha release.

## Acknowledgements

Nirvana Shell would not exist without the creativity and effort
of [Dhrruv Sharma](https://github.com/dhrruvsharma), the original
developer of the shell on which this project is based.

The original Git history, copyright notices, license and
upstream contributor acknowledgements are retained.

See [UPSTREAM.md](UPSTREAM.md) for the original project
documentation and complete upstream credits.

## License

Licensed under the GNU General Public License v3.0 or later.

Original copyright (C) 2026 dhrruvsharma.

Nirvana Shell includes modifications developed in December 2026
and is maintained independently of the original project.

See [LICENSE](LICENSE) for the complete license terms.

![](previews/rice-screenshots/theme-wasteland.jpg)

Quickshell rice for Hyprland, niri and Umbriel. Each desktop theme takes its colours from the wallpaper. For installation and details, see [quickshell/README.md](quickshell/README.md).

## Desktop themes

| | |
|:-:|:-:|
| ![](previews/rice-screenshots/theme-hud.jpg) **HUD** | ![](previews/rice-screenshots/theme-terminal.jpg) **Mainframe** |
| ![](previews/rice-screenshots/theme-cosmos.jpg) **Astral** | ![](previews/rice-screenshots/theme-zen.jpg) **Still** |
| ![](previews/rice-screenshots/theme-xianxia.jpg) **Cave Abode** | ![](previews/rice-screenshots/theme-cyberpunk.jpg) **Neon Noir** |
| ![](previews/rice-screenshots/theme-wabisabi.jpg) **Wabi-sabi** | ![](previews/rice-screenshots/theme-artdeco.jpg) **Art Deco** |
| ![](previews/rice-screenshots/theme-gothic.jpg) **Cathedral** | ![](previews/rice-screenshots/theme-newspaper.jpg) **Broadsheet** |
| ![](previews/rice-screenshots/theme-observatory.jpg) **Observatory** | ![](previews/rice-screenshots/theme-abyss.jpg) **Abyss** |
| ![](previews/rice-screenshots/theme-devaloka.jpg) **Devaloka** | ![](previews/rice-screenshots/theme-siege.jpg) **Siege** |

The Wasteland theme is shown at the top.

## In use

![](previews/rice-screenshots/work-cyberpunk.jpg)

| | |
|:-:|:-:|
| ![](previews/rice-screenshots/work-terminal.jpg) | ![](previews/rice-screenshots/work-wabisabi.jpg) |

## Panels

| | |
|:-:|:-:|
| ![](previews/rice-screenshots/panel-themes.jpg) **Themes: desktop** | ![](previews/rice-screenshots/panel-lock.jpg) **Themes: lock screen** |
| ![](previews/rice-screenshots/panel-control.jpg) **Control center** | ![](previews/rice-screenshots/panel-launcher.jpg) **Launcher** |
| ![](previews/rice-screenshots/panel-pet.jpg) **Pet hub** | |

## Credits

Parts of this shell are ported from [zesis-shell](https://github.com/zesis-shell/zesis) by Squirrel Modeller, which is licensed under GPL-3.0-or-later:

- **Cava visualizer**: `quickshell/shaders/cava.frag` (verbatim but for one line) and `quickshell/components/CavaShader.qml`
- **Workspace disc**: `quickshell/modules/workspacedisc/` and `quickshell/services/WorkspaceDiscService.qml`
- **Bar atom/island logic**: `quickshell/services/BarLayout.qml` and `quickshell/modules/bar/TopBar.qml`

Each of these files has a header that names its upstream source.

The panorama's shader and its projection maths come from [Panaroma Workspace Switcher](https://github.com/hawike22405/Panaroma-Workspace-Switcher) by hawike22405 (MIT): `quickshell/shaders/panorama.frag` and `quickshell/modules/panorama/Projection.js` keep its copyright and permission notice. The rest of the panorama (taking the pictures, switching, the swipe, the overview) is written for this shell.

The wallpaper picker's fan design (blades of wallpapers opening from a numbered hub on the screen's edge) is modelled on a view mode shown in [skwd-wall](https://github.com/liixini/skwd-wall) by liixini (MIT). No code is taken from it: `quickshell/modules/wallpaper/FanWedge.qml`, `FanHub.qml` and `quickshell/shaders/fan_wedge.frag` are written for this shell.

The wallpaper picker's carousel design (whole-wallpaper cards on a ring seen in 3D, the one in front flat in the middle and the rest turning away round its sides and sinking behind it) is modelled on the 3D layout of [Wallestile](https://github.com/coderPriyanshu007/Wallestile) by coderPriyanshu007. No code is taken from it: `quickshell/modules/wallpaper/CarouselCard.qml` and the carousel in `quickshell/modules/wallpaper/Wallpaper.qml` are written for this shell.

The Chikari and NovelArrow novel sources are ported to Python from [lnreader-plugins](https://github.com/LNReader/lnreader-plugins) by the LNReader project (MIT, copyright (c) 2021 Rajarshee Chatterjee): `quickshell/scripts/novel_server/providers/chikari.py` and `novelarrow.py` keep its copyright and permission notice. The FreeWebNovel source (`freewebnovel.py`) fetches its chapter list the way LNReader's plugin does.

## License

Copyright (C) 2026 dhrruvsharma

This project is licensed under the [GNU General Public License v3.0](LICENSE) or later. You can use, modify and redistribute it, but redistributed versions must stay under the same license and include their source.

## Useless Graph

<a href="https://star-history.com/#dhrruvsharma/shell&Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=dhrruvsharma/shell&type=Date&theme=dark" />
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=dhrruvsharma/shell&type=Date" />
    <img alt="Star history chart" src="https://api.star-history.com/svg?repos=dhrruvsharma/shell&type=Date" />
  </picture>
</a>

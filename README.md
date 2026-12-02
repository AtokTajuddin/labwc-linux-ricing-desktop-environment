<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.svg">
    <img alt="labwc + DMS" src="assets/logo-light.svg" width="720">
  </picture>
</p>

<p align="center">
  <a href="https://archlinux.org"><img alt="Arch Linux: supported" src="https://img.shields.io/badge/Arch_Linux-supported-1793D1?logo=archlinux&logoColor=white"></a>
  <a href="https://fedoraproject.org"><img alt="Fedora: supported" src="https://img.shields.io/badge/Fedora-supported-51A2DA?logo=fedora&logoColor=white"></a>
  <a href="https://wayland.freedesktop.org"><img alt="Wayland" src="https://img.shields.io/badge/Wayland-native-FFBC00?logo=wayland&logoColor=white"></a>
  <a href="https://github.com/labwc/labwc"><img alt="labwc 0.20" src="https://img.shields.io/badge/labwc-0.20-6750a4"></a>
  <a href="https://github.com/duxlabs-dev/dux-shell"><img alt="DMS 2.1" src="https://img.shields.io/badge/DMS-2.1-6750a4"></a>
  <a href="#rendering-modes"><img alt="GPU: hybrid, single or none" src="https://img.shields.io/badge/GPU-hybrid_%7C_single_%7C_none-4f378b"></a>
</p>

<p align="center">
  <a href="https://github.com/AtokTajuddin/labwc-linux-ricing-desktop-environment/actions/workflows/check.yml"><img alt="checks" src="https://img.shields.io/github/actions/workflow/status/AtokTajuddin/labwc-linux-ricing-desktop-environment/check.yml?branch=main&label=checks&logo=githubactions&logoColor=white"></a>
  <a href="https://github.com/AtokTajuddin/labwc-linux-ricing-desktop-environment/commits/main"><img alt="last commit" src="https://img.shields.io/github/last-commit/AtokTajuddin/labwc-linux-ricing-desktop-environment/main"></a>
  <a href="https://github.com/AtokTajuddin/labwc-linux-ricing-desktop-environment"><img alt="repo size" src="https://img.shields.io/github/repo-size/AtokTajuddin/labwc-linux-ricing-desktop-environment"></a>
  <a href="https://github.com/AtokTajuddin/labwc-linux-ricing-desktop-environment/stargazers"><img alt="stars" src="https://img.shields.io/github/stars/AtokTajuddin/labwc-linux-ricing-desktop-environment?style=flat&logo=github"></a>
</p>

A light, mouse-first Wayland desktop that behaves like KDE Plasma or GNOME. It uses
[labwc](https://github.com/labwc/labwc) as the compositor and
[DMS (Dux Modular Shell)](https://github.com/duxlabs-dev/dux-shell) as the bar, dock,
launcher, notification center and lock screen.

Built and used daily on a hybrid-GPU laptop (AMD 680M + RTX 3070) running CachyOS. The
installer supports Arch-based and Fedora-based systems.

![Desktop](screenshots/desktop.webp)

![Terminals snapped side by side](screenshots/terminals.webp)

| Launcher | Control center |
|---|---|
| ![Launcher](screenshots/launcher.webp) | ![Control center](screenshots/control-center.webp) |

## What you get

- **Plasma-style top bar.** It hides while a maximized or fullscreen window is on the
  current workspace and comes back when there is none, like Plasma's "Dodge Windows". DMS
  has no smart hide on labwc, so the `smartBarHide` plugin provides it.
- **macOS-style dock.** It auto-hides, has no background box, magnifies icons on hover,
  and shows dots under running apps. Pinned and running icons are merged into one, for
  every app. The `dockPinMatch` plugin maps window app-ids to the pinned `.desktop` ids
  automatically.
- **Pomodoro timer in the bar.** It sits next to the clock and uses the DMS theme
  colors. Left click opens the panel with the timer, phase switcher and settings
  (focus, short and long break length, rounds, auto-start, notification, sound). Right
  click starts or pauses. The timer keeps running across DMS restarts and is the same on
  every monitor.
- **Titlebars that follow the wallpaper theme.** `labwc-dms-theme` turns the DMS matugen
  palette into a labwc theme and regenerates it whenever the DMS colors change.
- **Runs with or without a GPU.** `labwc-session` picks the rendering setup at every
  login:
  - On hybrid laptops it renders on the GPU that drives the built-in panel, so the
    NVIDIA dGPU never draws the desktop. The dGPU is only added when a monitor is
    plugged into one of its ports at login.
  - Without a 3D-capable GPU (VMs without 3D acceleration, servers, `simpledrm`/`efifb`
    framebuffers, missing drivers) it switches to software rendering. labwc draws with
    pixman, and DMS and Ghostty use Mesa llvmpipe.
  - If labwc fails to start on the GPU, it retries in software mode automatically.
- **Touchpad.** Three-finger swipe switches workspace, with natural scroll and tap to
  click.
- **Quiet desktop.** Left/middle click and scroll on the wallpaper do nothing. Right
  click opens a small desktop menu.
- **Ghostty** is the default terminal. Its own config is not part of this repo, so it
  keeps whatever you already have in `~/.config/ghostty`.

## Install

```sh
git clone https://github.com/AtokTajuddin/labwc-linux-ricing-desktop-environment.git
cd labwc-linux-ricing-desktop-environment
./install.sh
```

Then log out, choose **labwc + DMS** on the login screen, and log in.

`install.sh` does the following:

- Detects Arch or Fedora (including derivatives such as CachyOS, EndeavourOS and Nobara).
- Installs the packages:
  - Arch uses `pacman`, plus `paru`/`yay` for `libinput-gestures`.
  - Fedora uses `dnf`, plus the `duxlabs/dms` and `scottames/ghostty` COPRs.
- Copies the config into `~`. Every file it replaces is backed up first to
  `~/.local/state/desktop-ricing/backups/<timestamp>/`.
- Adds the login session to `/usr/share/wayland-sessions/`.
- Adds you to the `input` group, which the touchpad gestures need.
- Merges the DMS tweaks (bar, dock, plugins, pinned apps) into your existing DMS
  settings, changing only the keys it sets. On a fresh install it waits for the first
  login, applies them, and restarts DMS once.

| Option | Effect |
|---|---|
| `--dry-run` | Show every step, change nothing |
| `--no-packages` | Only deploy the config |
| `--no-system` | Skip everything that needs `sudo` |

After installing, set your display scale and mode in `~/.config/labwc/outputs.sh` (run
`wlr-randr` to list outputs).

### Keeping the repo up to date

`./sync.sh` copies the live config from your machine back into the repo, turning your
home path into `@HOME@`. Check the result with `git diff` and commit.

## Shortcuts

| Keys | Action |
|---|---|
| `Super` / `Alt+Space` / `Alt+F2` | App launcher |
| `Ctrl+Alt+T` / `Super+Enter` | Ghostty |
| `Super+E` | File manager |
| `Alt+Tab` / `Super+Tab` | Switch windows |
| `Super+Left` / `Super+Right` | Snap to the left or right half |
| `Super+Up` / `Super+Down` | Maximize / minimize |
| `Super+D` | Show desktop |
| `F11` | Fullscreen |
| `Alt+F4` / `Super+Q` | Close window |
| `Super+Ctrl+Left/Right`, `Ctrl+Alt+Left/Right` | Previous/next workspace |
| `Super+Ctrl+Shift+Left/Right` | Move window to the previous/next workspace |
| Three-finger swipe | Previous/next workspace |
| `Print` / `Super+Shift+S` | Screenshot of a selected region |
| `Super+Print` / `Shift+Print` | Screenshot of the whole screen |
| `Super+V` | Clipboard history |
| `Super+N` | Notifications |
| `Super+,` | DMS settings |
| `Super+L` | Lock |
| `Super+Escape` | Power menu |
| `Super+Shift+R` | Reload labwc config |
| `Super` + left/right drag | Move / resize a window |

Screenshots are saved to `~/Pictures/Screenshots` and copied to the clipboard.

The Pomodoro timer can also be driven from a terminal or your own keybinds:
`dms ipc call pomodoro toggle` (or `start`, `pause`, `reset`, `skip`, `status`).

## Layout

```
home/.config/labwc/        rc.xml, menu.xml, environment, autostart, outputs.sh
home/.config/dms/plugins/  smartBarHide, dockPinMatch (daemons), pomodoro (bar widget)
home/.local/bin/           labwc-session (GPU-aware launcher), labwc-dms-theme
dms/overrides.json         DMS settings applied on top of yours
scripts/ricing-apply-dms   merges overrides.json into the DMS config
system/                    login session entry
tests/                     rendering-mode detection tests (run in CI)
assets/                    logo
```

## Rendering modes

`labwc-session --check` prints the mode it would use and the environment it sets.

| Mode | When | Setup |
|---|---|---|
| `hybrid` | More than one GPU | Only the GPU behind the built-in display, plus any GPU with a monitor connected |
| `gpu` | One 3D-capable GPU | wlroots defaults |
| `software` | No render node, or only KMS-only drivers (`simpledrm`, `efifb`, `bochs`, `qxl`, `vboxvideo`, ...) | `WLR_RENDERER=pixman`, `LIBGL_ALWAYS_SOFTWARE=1` (llvmpipe), software cursor |

To force a mode, set `LABWC_RENDER_MODE=software` or `LABWC_RENDER_MODE=gpu`, for
example in the `Exec=` line of `/usr/share/wayland-sessions/labwc-hybrid.desktop`. In
software mode everything runs on the CPU. If it feels slow, turn off blur and
animations in DMS settings.

## Notes

- labwc's foreign-toplevel protocol does not report window geometry or workspace.
  Because of that, `smartBarHide` treats a window as belonging to the workspace where it
  was opened or last focused. A normal window dragged under the bar does not hide it.
- Screen sharing uses `xdg-desktop-portal-wlr`, which shares a whole output, not a single
  window.
- On Fedora, Ghostty comes from a community COPR.

#!/usr/bin/env bash
# desktop-ricing installer: labwc + DMS (Dux Modular Shell) desktop for Arch and Fedora.
#
#   ./install.sh                 full install (packages, user config, session entry, DMS tweaks)
#   ./install.sh --no-packages   only deploy configs
#   ./install.sh --no-system     skip everything that needs sudo (packages, session file, groups)
#   ./install.sh --dry-run       print what would happen, change nothing
#
# Existing files are backed up to ~/.local/state/desktop-ricing/backups/<timestamp>/.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$HOME/.local/state/desktop-ricing/backups/$STAMP"
DO_PACKAGES=1
DO_SYSTEM=1
DRY=0

for arg in "$@"; do
    case "$arg" in
        --no-packages) DO_PACKAGES=0 ;;
        --no-system) DO_SYSTEM=0; DO_PACKAGES=0 ;;
        --dry-run) DRY=1 ;;
        -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
        *) echo "unknown option: $arg" >&2; exit 1 ;;
    esac
done

c_info=$'\e[1;34m'; c_ok=$'\e[1;32m'; c_warn=$'\e[1;33m'; c_off=$'\e[0m'
info() { printf '%s==>%s %s\n' "$c_info" "$c_off" "$*"; }
ok()   { printf '%s ok%s %s\n' "$c_ok" "$c_off" "$*"; }
warn() { printf '%s !!%s %s\n' "$c_warn" "$c_off" "$*"; }
run()  { if [ "$DRY" = 1 ]; then echo "   [dry-run] $*"; else "$@"; fi; }

[ "$(id -u)" = 0 ] && { echo "Run as your normal user, not root (sudo is used where needed)." >&2; exit 1; }

# ---------------------------------------------------------------- distro
. /etc/os-release
DISTRO=""
case " ${ID:-} ${ID_LIKE:-} " in
    *" arch "*) DISTRO=arch ;;
    *" fedora "*) DISTRO=fedora ;;
esac
[ -n "$DISTRO" ] || { echo "Unsupported distro: ${PRETTY_NAME:-unknown} (Arch- or Fedora-based only)." >&2; exit 1; }
info "Detected ${PRETTY_NAME:-$ID} -> $DISTRO"

ARCH_PKGS=(
    labwc dux-shell quickshell matugen xorg-xwayland
    xdg-desktop-portal xdg-desktop-portal-wlr xdg-desktop-portal-gtk
    wtype wlr-randr swayidle wl-clipboard cliphist inotify-tools libinput-tools
    grim slurp ghostty fish python libxml2 gnome-keyring polkit
    inter-font ttf-cascadia-code-nerd breeze-cursors mesa
)
FEDORA_PKGS=(
    labwc dms quickshell matugen xorg-x11-server-Xwayland
    xdg-desktop-portal xdg-desktop-portal-wlr xdg-desktop-portal-gtk
    wtype wlr-randr swayidle wl-clipboard cliphist inotify-tools libinput-utils
    grim slurp ghostty fish python3 libxml2 gnome-keyring polkit git make
    rsms-inter-fonts breeze-cursor-theme mesa-dri-drivers mesa-libEGL mesa-libGL
)
# Fedora has no packaged "CaskaydiaCove Nerd Font"; Ghostty falls back to another
# monospace font until one is installed from https://www.nerdfonts.com.

install_arch() {
    info "Installing packages with pacman"
    run sudo pacman -S --needed --noconfirm "${ARCH_PKGS[@]}"
    if ! command -v libinput-gestures >/dev/null; then
        if pacman -Si libinput-gestures >/dev/null 2>&1; then
            run sudo pacman -S --needed --noconfirm libinput-gestures
        elif command -v paru >/dev/null; then
            run paru -S --needed --noconfirm libinput-gestures
        elif command -v yay >/dev/null; then
            run yay -S --needed --noconfirm libinput-gestures
        else
            install_gestures_from_source
        fi
    fi
}

install_fedora() {
    info "Enabling COPR repos (duxlabs/dms, scottames/ghostty)"
    run sudo dnf install -y dnf-plugins-core
    run sudo dnf copr enable -y duxlabs/dms
    run sudo dnf copr enable -y scottames/ghostty
    info "Installing packages with dnf"
    local skip=(--setopt=strict=0)
    dnf --version 2>/dev/null | grep -qi dnf5 && skip=(--skip-unavailable)
    run sudo dnf install -y "${skip[@]}" "${FEDORA_PKGS[@]}"
    command -v libinput-gestures >/dev/null || install_gestures_from_source
}

install_gestures_from_source() {
    info "Installing libinput-gestures from source (github.com/bulletmark/libinput-gestures)"
    local tmp; tmp="$(mktemp -d)"
    run git clone --depth 1 https://github.com/bulletmark/libinput-gestures.git "$tmp/libinput-gestures"
    run sudo make -C "$tmp/libinput-gestures" install
}

if [ "$DO_PACKAGES" = 1 ]; then
    "install_$DISTRO"
else
    info "Skipping packages"
fi

# ---------------------------------------------------------------- user files
backup() {
    local target="$1"
    if [ -e "$target" ] && [ "$DRY" = 0 ]; then
        mkdir -p "$BACKUP/$(dirname "${target#"$HOME"/}")"
        cp -a "$target" "$BACKUP/${target#"$HOME"/}"
    fi
}

deploy() { # deploy <repo-relative src> <absolute dest>
    local src="$REPO/$1" dest="$2"
    backup "$dest"
    if [ "$DRY" = 1 ]; then echo "   [dry-run] install $1 -> $dest"; return; fi
    mkdir -p "$(dirname "$dest")"
    if grep -Iq . "$src" 2>/dev/null && grep -q '@HOME@' "$src"; then
        sed "s#@HOME@#$HOME#g" "$src" > "$dest"
        chmod --reference="$src" "$dest"
    else
        cp -a "$src" "$dest"
    fi
}

info "Deploying user config (backups in $BACKUP)"
while IFS= read -r -d '' f; do
    rel="${f#"$REPO"/home/}"
    deploy "home/$rel" "$HOME/$rel"
done < <(find "$REPO/home" -type f -print0)
deploy scripts/ricing-apply-dms "$HOME/.local/bin/ricing-apply-dms"
deploy dms/overrides.json "$HOME/.local/share/desktop-ricing/dms-overrides.json"
run mkdir -p "$HOME/Pictures/Screenshots"
ok "user config deployed"

# ---------------------------------------------------------------- system bits
if [ "$DO_SYSTEM" = 1 ]; then
    info "Installing the 'labwc + DMS' login session"
    tmpdesk="$(mktemp)"
    sed "s#@HOME@#$HOME#g" "$REPO/system/labwc-hybrid.desktop.in" > "$tmpdesk"
    run sudo install -Dm644 "$tmpdesk" /usr/share/wayland-sessions/labwc-hybrid.desktop
    rm -f "$tmpdesk"
    if ! id -nG "$USER" | tr ' ' '\n' | grep -qx input; then
        info "Adding $USER to the 'input' group (touchpad gestures; needs re-login)"
        run sudo usermod -aG input "$USER"
    fi
else
    warn "Skipped session entry and input group (--no-system)"
fi

# ---------------------------------------------------------------- desktop tweaks
info "Applying desktop tweaks"
if command -v gsettings >/dev/null; then
    run gsettings set org.gnome.desktop.interface cursor-size 32 || true
fi
if [ -f "$HOME/.config/kdeglobals" ] && command -v kwriteconfig6 >/dev/null; then
    backup "$HOME/.config/kdeglobals"
    run kwriteconfig6 --file kdeglobals --group General --key TerminalApplication ghostty
    run kwriteconfig6 --file kdeglobals --group General --key TerminalService com.mitchellh.ghostty.desktop
fi

# ---------------------------------------------------------------- DMS overrides
if [ -f "$HOME/.config/dms/settings.json" ]; then
    info "Applying DMS overrides now"
    run "$HOME/.local/bin/ricing-apply-dms"
else
    info "DMS has not run yet: overrides will be applied automatically on first login"
    run mkdir -p "$HOME/.local/state/desktop-ricing"
    run touch "$HOME/.local/state/desktop-ricing/dms-pending"
fi

# ---------------------------------------------------------------- verify
info "Checking required commands"
missing=()
for cmd in labwc dms quickshell ghostty fish wtype wlr-randr swayidle wl-paste cliphist inotifywait libinput-gestures grim slurp python3; do
    command -v "$cmd" >/dev/null || missing+=("$cmd")
done
if [ "${#missing[@]}" -eq 0 ]; then
    ok "all required commands found"
else
    warn "missing: ${missing[*]} (install them manually, then re-run with --no-packages)"
fi

mode_line="$(sh "$REPO/home/.local/bin/labwc-session" --check 2>/dev/null | head -1)"
[ -n "$mode_line" ] && info "Rendering at login: $mode_line (software = no 3D GPU, CPU rendering)"

echo
ok "Done. Log out, pick 'labwc + DMS' on the login screen, and log in."
echo "   Edit ~/.config/labwc/outputs.sh for your monitor scale/mode."

#!/usr/bin/env bash
#
# kwin-sticky-move - build, install and activate the KWin plugin
#
# Adds /usr/lib/qt6/plugins/kwin/plugins/stickymove.so. Nothing is replaced, so
# there is nothing to back up: removing the file undoes the installation. The
# plugin is loaded into the running compositor over D-Bus, so no logout.
#
# SPDX-License-Identifier: GPL-2.0-or-later

set -euo pipefail

PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$PROJECT_DIR/build"
PLUGIN_DIR="/usr/lib/qt6/plugins/kwin/plugins"
KCM_DIR="/usr/lib/qt6/plugins/plasma/kcms/systemsettings"
PLUGIN_NAME="stickymove"
KCM_NAME="kcm_stickymove"
HOOK_FILE="/etc/pacman.d/hooks/95-kwin-sticky-move.hook"

load_plugin=1
install_hook=1
modifier=""
tolerance=""
always_on=""

msg()  { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m::\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m::\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<EOF
Usage: ${0##*/} [options]

  --modifier <key>   Alt (default), Meta, Ctrl or Shift
  --tolerance <px>   How close two edges count as stuck (default 8)
  --always-on        Move stuck windows on every drag, no modifier needed
  --no-load          Install only, activate at next login
  --no-hook          Skip the pacman rebuild-reminder hook
  -h, --help         This text

Installing into /usr needs your sudo password.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --modifier) modifier="${2:-}"; shift ;;
        --tolerance) tolerance="${2:-}"; shift ;;
        --always-on) always_on="false" ;;   # value for RequireModifier
        --no-load) load_plugin=0 ;;
        --no-hook) install_hook=0 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; die "unknown option: $1" ;;
    esac
    shift
done

[[ $EUID -ne 0 ]] || die "run this as your normal user - it calls sudo where it needs to."
command -v pacman >/dev/null || die "this installer targets Arch Linux (pacman not found)."
[[ -f /usr/include/kwin/plugin.h ]] || die "KWin headers not found - install the kwin package."

QDBUS="$(command -v qdbus6 || command -v qdbus || true)"

# --- version sanity ----------------------------------------------------------
# A KWin plugin is ABI-tied: its interface id carries KWin's version, and the
# build uses the installed headers. If KWin was upgraded since login, the
# running compositor is older than what we are about to build against.
HEADER_VERSION="$(sed -n 's/^#define KWIN_PLUGIN_VERSION_STRING "\(.*\)"/\1/p' /usr/include/kwin/config-kwin.h)"
RUNNING_VERSION=""
if [[ -n $QDBUS ]]; then
    RUNNING_VERSION="$("$QDBUS" org.kde.KWin /KWin org.kde.KWin.supportInformation 2>/dev/null | sed -n 's/^KWin version: //p' | head -1)"
fi
msg "KWin headers: ${HEADER_VERSION:-unknown}${RUNNING_VERSION:+, running: $RUNNING_VERSION}"
if [[ -n $RUNNING_VERSION && -n $HEADER_VERSION && $RUNNING_VERSION != "$HEADER_VERSION" ]]; then
    warn "The running KWin ($RUNNING_VERSION) is older than the installed one ($HEADER_VERSION)."
    warn "The plugin will only load after you log out and back in."
    load_plugin=0
fi

# --- build dependencies ------------------------------------------------------
missing=()
for pkg in extra-cmake-modules cmake ninja gcc; do
    pacman -Qq "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
done
if (( ${#missing[@]} )); then
    msg "Installing build dependencies: ${missing[*]}"
    sudo pacman -S --needed --noconfirm "${missing[@]}"
fi

# --- build -------------------------------------------------------------------
msg "Building ..."
BUILD_LOG="$BUILD_DIR/build.log"
mkdir -p "$BUILD_DIR"
: > "$BUILD_LOG"
if ! cmake -S "$PROJECT_DIR" -B "$BUILD_DIR/cmake" -G Ninja \
           -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr >>"$BUILD_LOG" 2>&1; then
    tail -25 "$BUILD_LOG" >&2
    die "cmake configure failed (full log: $BUILD_LOG)"
fi
if ! cmake --build "$BUILD_DIR/cmake" >>"$BUILD_LOG" 2>&1; then
    tail -25 "$BUILD_LOG" >&2
    die "build failed (full log: $BUILD_LOG)"
fi

BUILT_SO="$(find "$BUILD_DIR/cmake" -name "$PLUGIN_NAME.so" -type f | head -1)"
[[ -n $BUILT_SO ]] || die "build produced no $PLUGIN_NAME.so."
BUILT_KCM="$(find "$BUILD_DIR/cmake" -name "$KCM_NAME.so" -type f | head -1)"
[[ -n $BUILT_KCM ]] || die "build produced no $KCM_NAME.so."
BUILT_KCM_DESKTOP="$(find "$BUILD_DIR/cmake" -name "$KCM_NAME.desktop" -type f | head -1)"
msg "Built $BUILT_SO"
msg "Built $BUILT_KCM"

# --- install -----------------------------------------------------------------
# Rename into place: KWin has the old file mapped once the plugin is loaded, and
# writing over it would corrupt the running compositor.
msg "Installing to $PLUGIN_DIR/$PLUGIN_NAME.so ..."
sudo install -d "$PLUGIN_DIR"
sudo install -Dm755 "$BUILT_SO" "$PLUGIN_DIR/.$PLUGIN_NAME.so.incoming"
sudo mv -f "$PLUGIN_DIR/.$PLUGIN_NAME.so.incoming" "$PLUGIN_DIR/$PLUGIN_NAME.so"

# System Settings module: Window Management -> Sticky Window Move
msg "Installing the settings module to $KCM_DIR/$KCM_NAME.so ..."
sudo install -d "$KCM_DIR"
sudo install -Dm755 "$BUILT_KCM" "$KCM_DIR/.$KCM_NAME.so.incoming"
sudo mv -f "$KCM_DIR/.$KCM_NAME.so.incoming" "$KCM_DIR/$KCM_NAME.so"
if [[ -n ${BUILT_KCM_DESKTOP:-} ]]; then
    # Lets KRunner and the application launcher find the page by name.
    sudo install -Dm644 "$BUILT_KCM_DESKTOP" "/usr/share/applications/$KCM_NAME.desktop"
    sudo update-desktop-database /usr/share/applications 2>/dev/null || true
fi

# --- configuration -----------------------------------------------------------
kwriteconfig6 --file kwinrc --group Plugins --key "${PLUGIN_NAME}Enabled" true

set_default() { # key value
    local current
    current="$(kreadconfig6 --file kwinrc --group StickyMove --key "$1" --default "" 2>/dev/null)"
    [[ -n $current ]] || kwriteconfig6 --file kwinrc --group StickyMove --key "$1" "$2"
}
set_default Modifier Alt
set_default Tolerance 8
set_default MinOverlap 1
set_default Transitive true
set_default RequireModifier true

[[ -n $modifier ]]  && kwriteconfig6 --file kwinrc --group StickyMove --key Modifier "$modifier"
[[ -n $tolerance ]] && kwriteconfig6 --file kwinrc --group StickyMove --key Tolerance "$tolerance"
[[ -n $always_on ]] && kwriteconfig6 --file kwinrc --group StickyMove --key RequireModifier "$always_on"

msg "Settings: kwinrc [StickyMove] Modifier=$(kreadconfig6 --file kwinrc --group StickyMove --key Modifier) Tolerance=$(kreadconfig6 --file kwinrc --group StickyMove --key Tolerance) RequireModifier=$(kreadconfig6 --file kwinrc --group StickyMove --key RequireModifier)"

# --- activate ----------------------------------------------------------------
if (( load_plugin )) && [[ -n $QDBUS ]]; then
    msg "Loading the plugin into the running KWin ..."
    "$QDBUS" org.kde.KWin /Plugins org.kde.KWin.Plugins.UnloadPlugin "$PLUGIN_NAME" >/dev/null 2>&1 || true
    if [[ "$("$QDBUS" org.kde.KWin /Plugins org.kde.KWin.Plugins.LoadPlugin "$PLUGIN_NAME" 2>&1)" == "true" ]]; then
        msg "Loaded."
    else
        warn "KWin refused to load it now (a replaced plugin often only reloads after a"
        warn "logout, because the old library stays mapped). Log out and back in."
    fi
fi

if (( install_hook )); then
    sudo install -d /etc/pacman.d/hooks
    sudo tee "$HOOK_FILE" >/dev/null <<EOF
# Installed by kwin-sticky-move
[Trigger]
Operation = Upgrade
Type = Package
Target = kwin

[Action]
Description = kwin-sticky-move: plugin must be rebuilt for the new KWin
When = PostTransaction
Exec = /usr/bin/bash -c 'printf "\n>> KWin was upgraded. The sticky-move plugin is built against the old\n>> version and will not load until you re-run %s\n\n" "$PROJECT_DIR/install.sh"'
EOF
    msg "Pacman hook installed at $HOOK_FILE"
fi

cat <<EOF

$(msg "Done.")
Hold $(kreadconfig6 --file kwinrc --group StickyMove --key Modifier) and drag a window: every window whose edge is stuck to it
comes along, following the chain (A stuck to B stuck to C moves all three).

Change the key and the rest in:
  System Settings -> Window Management -> Sticky Window Move
  (or run: kcmshell6 kcm_stickymove)

From the shell it also works, and applies live:
  kwriteconfig6 --notify --file kwinrc --group StickyMove --key Modifier Meta

To remove: $PROJECT_DIR/uninstall.sh
EOF

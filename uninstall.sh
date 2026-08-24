#!/usr/bin/env bash
#
# kwin-sticky-move - remove the plugin
#
# SPDX-License-Identifier: GPL-2.0-or-later

set -euo pipefail

PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="/usr/lib/qt6/plugins/kwin/plugins"
KCM_DIR="/usr/lib/qt6/plugins/plasma/kcms/systemsettings"
PLUGIN_NAME="stickymove"
KCM_NAME="kcm_stickymove"
HOOK_FILE="/etc/pacman.d/hooks/95-kwin-sticky-move.hook"

purge_config=0

msg() { printf '\033[1;34m::\033[0m %s\n' "$*"; }
die() { printf '\033[1;31m::\033[0m %s\n' "$*" >&2; exit 1; }

while [[ $# -gt 0 ]]; do
    case "$1" in
        --purge) purge_config=1 ;;
        -h|--help) printf 'Usage: %s [--purge]\n\n  --purge  also drop the [StickyMove] settings from kwinrc\n' "${0##*/}"; exit 0 ;;
        *) die "unknown option: $1" ;;
    esac
    shift
done

[[ $EUID -ne 0 ]] || die "run this as your normal user - it calls sudo where it needs to."

QDBUS="$(command -v qdbus6 || command -v qdbus || true)"
if [[ -n $QDBUS ]]; then
    msg "Unloading from the running KWin ..."
    "$QDBUS" org.kde.KWin /Plugins org.kde.KWin.Plugins.UnloadPlugin "$PLUGIN_NAME" >/dev/null 2>&1 || true
fi

msg "Removing files ..."
sudo rm -f "$PLUGIN_DIR/$PLUGIN_NAME.so" "$HOOK_FILE"
sudo rm -f "$KCM_DIR/$KCM_NAME.so" "/usr/share/applications/$KCM_NAME.desktop"

kwriteconfig6 --file kwinrc --group Plugins --key "${PLUGIN_NAME}Enabled" false
if (( purge_config )); then
    kwriteconfig6 --file kwinrc --group StickyMove --key Modifier --delete 2>/dev/null || true
    for key in Tolerance MinOverlap Transitive RequireModifier; do
        kwriteconfig6 --file kwinrc --group StickyMove --key "$key" --delete 2>/dev/null || true
    done
fi

msg "Done - windows drag on their own again. ($PROJECT_DIR is untouched.)"

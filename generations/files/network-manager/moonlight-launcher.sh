#!/usr/bin/env bash
set -euo pipefail

# Moonlight profile launcher based on the active NetworkManager connection.
#
# Note: moonlight-qt does not provide a native --profile CLI flag, so profiles
# are implemented by launching Moonlight with a per-profile XDG_CONFIG_HOME
# directory under ~/.config/moonlight-profiles/<profile>/.
#
# On a profile's first run, your existing default Moonlight.conf (if present) is
# copied in automatically so pairing certificates and paired hosts carry over.
# Any subsequent settings changes stay isolated to that profile.

MOONLIGHT_BIN="${MOONLIGHT_BIN:-moonlight}"
BASE_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
PROFILES_DIR="$BASE_CONFIG_HOME/moonlight-profiles"
MOONLIGHT_CONF_REL="Moonlight Game Streaming Project/Moonlight.conf"
DEFAULT_CONF="$BASE_CONFIG_HOME/$MOONLIGHT_CONF_REL"

# Priority-ordered mapping of "NetworkManager Connection Name:Profile Name"
# Use exact connection names as shown by: nmcli -t -f NAME connection show --active
# The first active match wins; if none match, unmodified Moonlight is launched.
CONNECTION_PROFILES=(
    "Gaming-Internal:lan-gaming"
    "Vodafone-A85307373:wireless-gaming"
)

usage() {
    cat <<EOF
Usage: $(basename "$0") [launcher-options] [--] [moonlight-args...]

Launches Moonlight with an isolated config profile selected from the currently
active NetworkManager connection. Falls back to unmodified Moonlight when no
configured connection is active.

Launcher options:
  -p, --profile <name>  Force a specific profile name (use 'default' for unmodified)
  -l, --list-profiles   Print configured connection -> profile mappings and exit
  -n, --dry-run         Show what would be launched without starting Moonlight
  -h, --help            Show this help message and exit

Configured mappings:
EOF
    local entry conn prof
    for entry in "${CONNECTION_PROFILES[@]}"; do
        conn="${entry%%:*}"
        prof="${entry#*:}"
        printf '  %-24s -> %s\n' "$conn" "$prof"
    done
}

detect_profile_from_nm() {
    if ! command -v nmcli >/dev/null 2>&1; then
        echo "[moonlight-launcher] Warning: nmcli not found; using default Moonlight config" >&2
        return 1
    fi

    local active_conns
    if ! active_conns="$(nmcli -t -f NAME connection show --active 2>/dev/null | sed 's/\\:/:/g')"; then
        echo "[moonlight-launcher] Warning: failed to query NetworkManager; using default Moonlight config" >&2
        return 1
    fi

    local entry conn prof
    for entry in "${CONNECTION_PROFILES[@]}"; do
        conn="${entry%%:*}"
        prof="${entry#*:}"
        if printf '%s\n' "$active_conns" | grep -Fxq -- "$conn"; then
            MATCHED_CONNECTION="$conn"
            SELECTED_PROFILE="$prof"
            return 0
        fi
    done

    return 1
}

FORCED_PROFILE=""
DRY_RUN=0
MATCHED_CONNECTION=""

while [ $# -gt 0 ]; do
    case "$1" in
        -p|--profile)
            if [ $# -lt 2 ]; then
                echo "[moonlight-launcher] Error: $1 requires a profile name" >&2
                exit 2
            fi
            FORCED_PROFILE="$2"
            shift 2
            ;;
        --profile=*)
            FORCED_PROFILE="${1#*=}"
            shift
            ;;
        -l|--list-profiles)
            for entry in "${CONNECTION_PROFILES[@]}"; do
                printf '%s -> %s (%s/%s)\n' "${entry%%:*}" "${entry#*:}" "$PROFILES_DIR" "${entry#*:}"
            done
            exit 0
            ;;
        -n|--dry-run)
            DRY_RUN=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        --)
            shift
            break
            ;;
        *)
            break
            ;;
    esac
done

SELECTED_PROFILE=""
if [ -n "$FORCED_PROFILE" ]; then
    if [ "$FORCED_PROFILE" != "default" ]; then
        if [[ "$FORCED_PROFILE" == */* || "$FORCED_PROFILE" == .* ]]; then
            echo "[moonlight-launcher] Error: invalid profile name '$FORCED_PROFILE'" >&2
            exit 2
        fi
        SELECTED_PROFILE="$FORCED_PROFILE"
        echo "[moonlight-launcher] Using forced profile '$SELECTED_PROFILE'" >&2
    else
        echo "[moonlight-launcher] Using default unmodified Moonlight config" >&2
    fi
else
    if detect_profile_from_nm; then
        echo "[moonlight-launcher] Active connection '$MATCHED_CONNECTION' -> profile '$SELECTED_PROFILE'" >&2
    else
        echo "[moonlight-launcher] No mapped connection active -> using default unmodified Moonlight config" >&2
    fi
fi

if [ -z "$SELECTED_PROFILE" ]; then
    if [ "$DRY_RUN" -eq 1 ]; then
        printf 'exec %q' "$MOONLIGHT_BIN"
        [ $# -gt 0 ] && printf ' %q' "$@"
        printf '\n'
        exit 0
    fi
    exec "$MOONLIGHT_BIN" "$@"
fi

PROFILE_XDG="$PROFILES_DIR/$SELECTED_PROFILE"
PROFILE_CONF="$PROFILE_XDG/$MOONLIGHT_CONF_REL"

if [ "$DRY_RUN" -eq 1 ]; then
    if [ ! -f "$PROFILE_CONF" ] && [ -f "$DEFAULT_CONF" ]; then
        echo "[moonlight-launcher] Would seed '$PROFILE_CONF' from '$DEFAULT_CONF'" >&2
    fi
    printf 'exec env XDG_CONFIG_HOME=%q %q' "$PROFILE_XDG" "$MOONLIGHT_BIN"
    [ $# -gt 0 ] && printf ' %q' "$@"
    printf '\n'
    exit 0
fi

# Seed profile config from the default config on first run to preserve pairing credentials
if [ ! -f "$PROFILE_CONF" ] && [ -f "$DEFAULT_CONF" ]; then
    mkdir -p "$(dirname "$PROFILE_CONF")"
    cp -- "$DEFAULT_CONF" "$PROFILE_CONF"
    echo "[moonlight-launcher] Initialized profile '$SELECTED_PROFILE' from '$DEFAULT_CONF'" >&2
else
    mkdir -p "$PROFILE_XDG"
fi

exec env XDG_CONFIG_HOME="$PROFILE_XDG" "$MOONLIGHT_BIN" "$@"

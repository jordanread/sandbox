#!/usr/bin/env bash
set -euo pipefail

. ./phases/storage.sh
# . ./phases/samba.sh
# . ./phases/docker.sh
# . ./phases/backup.sh

# ---------------------------------------
# Config
# ---------------------------------------
USER_NAME=$(whoami)
HOST_NAME=$(hostname)
HOMELAB_NAME="$HOST_NAME"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE_DIR="$SCRIPT_DIR/templates"
DRY_RUN=true

[[ "${1:-}" == "--apply" ]] && DRY_RUN=false

# ---------------------------------------
# Helpers
# ---------------------------------------
run_cmd() {
    if [[ "$DRY_RUN" == true ]]; then
        echo "[DRY RUN] $*"
    else
        "$@"
    fi
}

confirm() {
    local response
    read -r -p "$1 [Y/n]: " response
    response=${response:-y}
    [[ "$response" =~ ^[Yy]$ ]]
}

log_manifest() {
    mkdir -p "$BASE_DIR"
    echo "$1" >> "$MANIFEST"
}

install_pkg() {
    if ! dpkg -s "$1" &>/dev/null; then
        run_cmd apt install -y "$1"
        log_manifest "Installed package: $1"
    else
        echo "$1 already installed"
    fi
}

run_phase() {
    local name="$1"
    shift
    echo ""
    echo "===== $name ====="
    if confirm "Run $name?"; then
        "$@"
    else
        echo "Skipping $name"
    fi
}

init_state() {
    mkdir -p "$BASE_DIR"
    touch "$STATE_FILE"
}

set_state() {
    local key="$1"
    local value="$2"

    # overwrite existing key if present
    if grep -q "^${key}=" "$STATE_FILE"; then
        sed -i "s|^${key}=.*|${key}=\"${value}\"|" "$STATE_FILE"
    else
        echo "${key}=\"${value}\"" >> "$STATE_FILE"
    fi
}

get_state() {
    local key="$1"
    grep "^${key}=" "$STATE_FILE" | cut -d= -f2- | tr -d '"'
}

append_template() {
    local template="$1"
    local target="$2"

    TMP_FILE=$(mktemp)
    cp "$template" "$TMP_FILE"

    # apply replacements
    sed -i "s|__CORE_ROOT__|$CORE_ROOT|g" "$TMP_FILE"

    run_cmd bash -c "cat '$TMP_FILE' >> '$target'"
    rm -f "$TMP_FILE"
}

# ---------------------------------------
# Root check
# ---------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo "Please run with sudo"
    exit 1
fi

# ---------------------------------------
# Banner
# ---------------------------------------
echo "======================================="
echo " Jordan's Homelab - Interactive Setup  "
echo "======================================="


[[ "$DRY_RUN" == true ]] && echo "⚠️  DRY RUN MODE"

echo "User: $USER_NAME"
echo "Host: $HOST_NAME"

if ! confirm "Assuming a homelab name of $HOST_NAME. Keep it?"; then
     read -r -p "Enter new homelab name [$HOMELAB_NAME]: " homelabname
    HOMELAB_NAME=${homelabname:-$HOMELAB_NAME}

    
fi
BASE_DIR="/opt/$HOMELAB_NAME"

if ! confirm "Using $BASE_DIR for on-device (mission critical) data storage. Keep it?"; then
    echo "‼️ NOT IMPLEMENTED YET ‼️"
    echo "Exiting..."
    exit 1
fi

STATE_FILE="$BASE_DIR/state.env"
MANIFEST="$BASE_DIR/manifest.txt"

init_state
set_state HOMELAB_NAME "$HOMELAB_NAME"


echo "Homelab name: $HOMELAB_NAME"
echo "Base Dir: $BASE_DIR"

run_cmd mkdir -p "$BASE_DIR"
run_cmd touch "$MANIFEST"
echo "Manifest: $MANIFEST"

# ---------------------------------------
# Required Phases
# ---------------------------------------

setup_base() {
    run_cmd apt update || true
    run_cmd apt full-upgrade -y || true

    for pkg in curl wget vim htop ufw lsb-release ca-certificates gnupg; do
        install_pkg "$pkg"
    done
}



# ---------------------------------------
# Execution
# ---------------------------------------

run_phase "Base Package Install" setup_base
run_phase "Storage Setup (Required)" setup_storage
# run_phase "Samba Setup" setup_samba
# run_phase "Docker Setup" setup_docker
# run_phase "Tailscale Setup" setup_tailscale
# run_phase "Backup Setup" setup_backup
#run_phase "Dashboard Setup" setup_dashboard
echo ""
echo "Setup complete."
# THIS DOES NOT GET UPDATED. PROBABLY NEED TO CONFIRM THE CORE DIRECTORY
echo "Manifest: $MANIFEST"
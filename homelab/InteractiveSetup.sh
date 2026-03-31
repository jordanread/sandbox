#!/usr/bin/env bash
set -euo pipefail

# ---------------------------------------
# Config
# ---------------------------------------
USER_NAME=$(whoami)
HOST_NAME=$(hostname)
THEHOLD_ROOT="/opt/thehold"
BASE_DIR="/opt/$HOST_NAME"
MANIFEST="$BASE_DIR/manifest.txt"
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
        run_cmd sudo apt install -y "$1"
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

select_device_uuid() {
    local var_name="$1"
    local prompt="$2"

    mapfile -t devices < <(lsblk -f -o NAME,UUID | tail -n +2)

    PS3="$prompt "
    select choice in "${devices[@]}"; do
        if [[ -n "$choice" ]]; then
            local uuid
            uuid=$(echo "$choice" | awk '{print $2}')
            declare -g "$var_name=$uuid"
            echo "Selected UUID: $uuid"
            break
        fi
    done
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
echo "   TheHold Interactive Setup"
echo "======================================="

[[ "$DRY_RUN" == true ]] && echo "⚠️  DRY RUN MODE"

echo "User: $USER_NAME"
echo "Host: $HOST_NAME"
echo "Base Dir: $BASE_DIR"

# ---------------------------------------
# Phases
# ---------------------------------------

setup_base() {
    run_cmd sudo apt update || true
    run_cmd sudo apt full-upgrade -y || true

    for pkg in curl wget git vim htop ufw lsb-release ca-certificates gnupg samba jq; do
        install_pkg "$pkg"
    done
}

setup_storage() {
    if ! confirm "Configure external drive?"; then
        return
    fi

    select_device_uuid SELECTED_UUID "Select a device:"

    if [[ -z "${SELECTED_UUID:-}" ]]; then
        echo "No UUID selected"
        return
    fi

    # Detect filesystem type
    FS_TYPE=$(blkid -o value -s TYPE UUID="$SELECTED_UUID")
    echo "Detected filesystem: $FS_TYPE"

    MOUNT_POINT="/mnt/storage"

    run_cmd sudo mkdir -p "$MOUNT_POINT"

    # Build fstab entry based on filesystem
    if [[ "$FS_TYPE" == "ext4" ]]; then
        FSTAB_ENTRY="UUID=$SELECTED_UUID $MOUNT_POINT ext4 defaults,nofail 0 2"
    else
        # ntfs / exfat
        FSTAB_ENTRY="UUID=$SELECTED_UUID $MOUNT_POINT $FS_TYPE defaults,nofail,uid=1000,gid=1000,umask=022 0 2"
    fi

    echo "Proposed fstab entry:"
    echo "$FSTAB_ENTRY"

    if confirm "Add this to /etc/fstab?"; then
        if ! grep -q "$SELECTED_UUID" /etc/fstab; then
            run_cmd bash -c "echo '$FSTAB_ENTRY' >> /etc/fstab"
            log_manifest "fstab: $FSTAB_ENTRY"
        else
            echo "Entry already exists in fstab"
        fi
    fi

    # Mount it
    if confirm "Mount now?"; then
        run_cmd sudo mount -a
    fi

    # Fix permissions
    run_cmd sudo chmod 755 "$MOUNT_POINT"

    echo "Storage setup complete at $MOUNT_POINT"
}

# ---------------------------------------
# Execution
# ---------------------------------------

run_phase "Base System Setup" setup_base
run_phase "Storage Setup" setup_storage

echo ""
echo "Setup complete."
echo "Manifest: $MANIFEST"
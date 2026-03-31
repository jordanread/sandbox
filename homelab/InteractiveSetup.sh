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

select_device_uuid() {
    local var_name="$1"
    local prompt="$2"

    echo ""
    echo "Available devices:"
    lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT,UUID

    echo ""

    mapfile -t lines < <(lsblk -nr -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT,UUID)

    local options=()
    local uuids=()

    for line in "${lines[@]}"; do
        uuid=$(echo "$line" | awk '{print $6}')
        [[ "$uuid" == "" ]] && continue

        options+=("$line")
        uuids+=("$uuid")
    done

    PS3="$prompt "
    select choice in "${options[@]}"; do
        if [[ -n "$choice" ]]; then
            local index=$((REPLY - 1))
            declare -g "$var_name=${uuids[$index]}"
            echo "Selected UUID: ${!var_name}"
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
    run_cmd apt update || true
    run_cmd apt full-upgrade -y || true

    for pkg in curl wget git vim htop ufw lsb-release ca-certificates gnupg samba jq; do
        install_pkg "$pkg"
    done
}

setup_storage() {
    select_device_uuid SELECTED_UUID "Select a device:"

    if [[ -z "${SELECTED_UUID:-}" ]]; then
        echo "No UUID selected"
        return
    fi

    # Detect filesystem type
    FS_TYPE=$(blkid -o value -s TYPE UUID="$SELECTED_UUID")
    echo "Detected filesystem: $FS_TYPE"

    # I WANT THIS TO BE CONFIGURABLE, AND I WANT THE DEFAULT TO BE THE LABEL OF THE PARTITION
    MOUNT_POINT="/mnt/storage"

    run_cmd mkdir -p "$MOUNT_POINT"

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
        run_cmd mount -a
    fi

    # Fix permissions
    run_cmd chmod 755 "$MOUNT_POINT"

    echo "Storage setup complete at $MOUNT_POINT"
}

setup_samba() {
    # AGAIN, NEED THIS TO BE THE CONFIGURED MOUNT POINT BUT SHOULD BE ABLE TO SHARE LOCAL FOLDERS TOO
    BASE_SHARE="/mnt/storage"

    # DON'T CREATE THE DIRECTORIES YET, BUT CYCLE THROUGH THE EXISTING DIRECTORIES ON THE EXTERNAL DRIVE AND DETERMINE IF THEY ARE TO BE SHARED
    run_cmd mkdir -p "$BASE_SHARE/shared"
    run_cmd mkdir -p "$BASE_SHARE/media"
    run_cmd mkdir -p "$BASE_SHARE/backups"

    run_cmd chmod -R 775 "$BASE_SHARE"
    run_cmd chown -R "$USER_NAME:$USER_NAME" "$BASE_SHARE"

    SMB_CONF="/etc/samba/smb.conf"

    if ! grep -q "\[shared\]" "$SMB_CONF"; then
        run_cmd bash -c "cat >> $SMB_CONF" <<EOF

[shared]
   path = $BASE_SHARE/shared
   browseable = yes
   read only = no
   guest ok = yes
   create mask = 0664
   directory mask = 0775

[media]
   path = $BASE_SHARE/media
   browseable = yes
   read only = no
   guest ok = yes

[backups]
   path = $BASE_SHARE/backups
   browseable = yes
   read only = no
   guest ok = no
EOF

        log_manifest "Configured Samba shares"
    else
        echo "Samba shares already configured"
    fi

    if confirm "Set Samba password for $USER_NAME?"; then
        smbpasswd -a "$USER_NAME"
    fi

    run_cmd systemctl restart smbd

    echo "Samba setup complete"
}

setup_caddy() {
    #Setup caddy. Choose subdomain (save for configuration of pihole if selected), auto add all containers to caddy config
}
setup_docker() {
    #Install docker packages

    #Configure Core docker-compose (Portainer, PiHole optional)

    #Configure Non-core docker-compose (not mission critical, may need external drive) - Need to list out potential docker containers to run (audiobookshelf, calibre-web, tiddlywiki/multi?, syncthing, joplin, shared docs/shared notes, immich, nextcloud)

    #autogenerate caddyfile
}

setup_backup() {
    # MAKE CONFIGURABLE
    BACKUP_SCRIPT="/home/pi/hold-backup.sh"
    cat <<'EOF' >"$BACKUP_SCRIPT"
#!/bin/bash
# hold-backup.sh - backup files listed in manifest to external drive

BACKUP_DIR="/mnt/20tb-drive/hold-backup"
mkdir -p "$BACKUP_DIR"

MANIFEST_FILE="/home/pi/hold-files-to-backup.txt"

while read -r FILE; do
    [[ "$FILE" =~ ^#.*$ ]] && continue
    [[ ! -e "$FILE" ]] && continue
    DEST="$BACKUP_DIR${FILE}"
    mkdir -p "$(dirname "$DEST")"
    cp -au "$FILE" "$DEST"
done < "$MANIFEST_FILE"

echo "Backup completed at $(date)."
EOF
    chmod +x "$BACKUP_SCRIPT"
    echo "Backup script created: $BACKUP_SCRIPT"
    echo "Add to cron (example: every night at 2am):"
    echo "0 2 * * * $BACKUP_SCRIPT >> /home/pi/hold-backup.log 2>&1"
}

setup_tailscale() {
    curl -fsSL https://tailscale.com/install.sh | sh
    tailscale up
    echo "Tailscale installed and connected."
}

setup_dashboard() 
{}
# ---------------------------------------
# Execution
# ---------------------------------------

run_phase "Base System Setup" setup_base
run_phase "Storage Setup" setup_storage
run_phase "Samba Setup" setup_samba
run_phase "Docker Setup" setup_docker
run_phase "Tailscale Setup" setup_tailscale
run_phase "Backup Setup" setup_backup
run_phase "Dashboard Setup" setup_dashboard
echo ""
echo "Setup complete."
echo "Manifest: $MANIFEST"
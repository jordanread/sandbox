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

select_device_uuid() {
    local var_name="$1"
    local prompt="$2"

    echo ""
    echo "Available devices:"
    lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT,UUID

    echo ""

    mapfile -t lines < <(lsblk -n -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT,UUID -P)

    local options=()
    local uuids=()

    for line in "${lines[@]}"; do
        eval "$line"

        # Skip entries without UUID
        [[ -z "${UUID:-}" ]] && continue

        # Skip system partitions (recommended)
        if [[ "$MOUNTPOINT" == "/" || "$MOUNTPOINT" == "/boot/firmware" ]]; then
            continue
        fi

        display="$NAME $SIZE $FSTYPE ${LABEL:-no-label} ${MOUNTPOINT:-unmounted}"

        options+=("$display")
        uuids+=("$UUID")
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

get_device_label() {
    blkid -o value -s LABEL UUID="$1" 2>/dev/null || true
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

mkdir -p "$BASE_DIR"
touch "$MANIFEST"
echo "Manifest: $MANIFEST"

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
    echo "DEBUG UUID: $SELECTED_UUID"
    if [[ -z "${SELECTED_UUID:-}" ]]; then
        echo "No UUID selected"
        return
    fi

    # Detect filesystem type
    if ! FS_TYPE=$(blkid -o value -s TYPE UUID="$SELECTED_UUID"); then
        echo "Error: Could not determine filesystem type for UUID $SELECTED_UUID"
        return
    fi  
    LABEL=$(get_device_label "$SELECTED_UUID")

    echo "Detected filesystem: $FS_TYPE"
    echo "Detected label: ${LABEL:-<none>}"

    # Default mount name = label OR fallback
    DEFAULT_NAME="${LABEL:-storage}"

    read -r -p "Enter mount name [$DEFAULT_NAME]: " MOUNT_NAME
    MOUNT_NAME=${MOUNT_NAME:-$DEFAULT_NAME}

    MOUNT_POINT="/mnt/$MOUNT_NAME"

    echo "Mount point will be: $MOUNT_POINT"

    run_cmd mkdir -p "$MOUNT_POINT"

    # Build fstab entry based on filesystem
    if [[ "$FS_TYPE" == "ext4" ]]; then
        FSTAB_ENTRY="UUID=$SELECTED_UUID $MOUNT_POINT ext4 defaults,nofail 0 2"
    else
        # ntfs / exfat
        uid=$(id -u "$USER_NAME")
        gid=$(id -g "$USER_NAME")
        FSTAB_ENTRY="UUID=$SELECTED_UUID $MOUNT_POINT $FS_TYPE defaults,nofail,uid=$uid,gid=$gid,umask=022 0 2"
    fi

    echo "Proposed fstab entry:"
    echo "$FSTAB_ENTRY"

    if confirm "Add this to /etc/fstab?"; then
        if ! grep -q "UUID=$SELECTED_UUID" /etc/fstab; then
            run_cmd bash -c "printf '%s\n' '$FSTAB_ENTRY' >> /etc/fstab"
        else
            echo "Entry already exists in fstab"
        fi
    fi

    # Mount it
    if confirm "Mount now?"; then
        if [[ -d "$MOUNT_POINT" && -n "$(ls -A "$MOUNT_POINT" 2>/dev/null)" ]]; then
            echo "WARNING: $MOUNT_POINT is not empty."
            echo "Mounting will hide existing files."
            confirm "Continue anyway?" || return
        fi
        run_cmd mount -a
    fi

    # Fix permissions
    run_cmd chmod 755 "$MOUNT_POINT"
    #For persistence so samba knows
    echo "$MOUNT_POINT" > "$BASE_DIR/mount_point"
    echo "Storage setup complete at $MOUNT_POINT"

    echo ""
    echo "Mounted filesystems:"
    run_cmd df -h | grep "$MOUNT_POINT" || true
}

setup_samba() {
    if ! confirm "Configure Samba shares?"; then
        return
    fi

    # Load mount point
    if [[ -f "$BASE_DIR/mount_point" ]]; then
        BASE_SHARE=$(cat "$BASE_DIR/mount_point")
    else
        read -r -p "Enter base directory to share [/mnt/storage]: " BASE_SHARE
        BASE_SHARE=${BASE_SHARE:-/mnt/storage}
    fi

    echo "Using base share: $BASE_SHARE"

    SMB_CONF="/etc/samba/smb.conf"

    # Ensure base permissions
    run_cmd chmod 755 "$BASE_SHARE"

    echo ""
    echo "Scanning directories in $BASE_SHARE..."
    mapfile -t dirs < <(find "$BASE_SHARE" -maxdepth 1 -mindepth 1 -type d)

    if [[ ${#dirs[@]} -eq 0 ]]; then
        echo "No directories found to share."
        return
    fi

    for dir in "${dirs[@]}"; do
        name=$(basename "$dir")

        if grep -q "\[$name\]" "$SMB_CONF"; then
            echo "Share [$name] already exists"
            continue
        fi

        echo ""
        echo "Directory: $dir"

        if confirm "Share this directory?"; then
            if confirm "Allow guest access?"; then
                GUEST="yes"
            else
                GUEST="no"
            fi

            run_cmd bash -c "cat >> $SMB_CONF" <<EOF

[$name]
   path = $dir
   browseable = yes
   read only = no
   guest ok = $GUEST
   create mask = 0664
   directory mask = 0775
EOF

            log_manifest "Samba share: $name -> $dir"
        fi
    done

    if confirm "Set Samba password for $USER_NAME?"; then
        smbpasswd -a "$USER_NAME"
    fi

    run_cmd systemctl restart smbd

    echo "Samba setup complete"
}

setup_docker() {
    echo "Setting up Docker..."

    read -r -p "Enter base domain [hold.flomads]: " BASE_DOMAIN
    BASE_DOMAIN=${BASE_DOMAIN:-hold.flomads}
    # ---------------------------------------
    # Install Docker (idempotent)
    # ---------------------------------------
    if ! command -v docker &>/dev/null; then
        run_cmd apt install -y ca-certificates curl gnupg

        run_cmd install -m 0755 -d /etc/apt/keyrings
        run_cmd bash -c "curl -fsSL https://download.docker.com/linux/debian/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg"

        run_cmd chmod a+r /etc/apt/keyrings/docker.gpg

        run_cmd bash -c "echo \
  \"deb [arch=\$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian \
  \$(. /etc/os-release && echo \$VERSION_CODENAME) stable\" > /etc/apt/sources.list.d/docker.list"

        run_cmd apt update
        run_cmd apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

        log_manifest "Installed Docker"
    else
        echo "Docker already installed"
    fi

    # ---------------------------------------
    # Add user to docker group
    # ---------------------------------------
    run_cmd usermod -aG docker "$USER_NAME"

    # ---------------------------------------
    # Core Docker Paths (LOCAL)
    # ---------------------------------------
    CORE_ROOT="$BASE_DIR/docker/core"
    run_cmd mkdir -p "$CORE_ROOT/data"

    CORE_COMPOSE="$CORE_ROOT/docker-compose.yml"
    run_cmd cp "$TEMPLATE_DIR/docker-compose.core.yml" "$CORE_COMPOSE"
    run_cmd sed -i "s|__CORE_ROOT__|$CORE_ROOT|g" "$CORE_COMPOSE"
    # ---------------------------------------
    # Optional Pi-hole selection
    # ---------------------------------------
    ENABLE_PIHOLE=false
    if confirm "Include Pi-hole in core stack?"; then
        ENABLE_PIHOLE=true
    fi

    # ---------------------------------------
    # Generate core docker-compose
    # ---------------------------------------
    if [[ ! -f "$CORE_COMPOSE" ]]; then
#         run_cmd bash -c "cat > $CORE_COMPOSE" <<EOF
# version: "3.8"

# services:
#   caddy:
#     image: caddy:latest
#     container_name: caddy
#     restart: unless-stopped
#     ports:
#       - "80:80"
#       - "443:443"
#     volumes:
#       - $CORE_ROOT/Caddyfile:/etc/caddy/Caddyfile
#       - $CORE_ROOT/data/caddy:/data
#       - $CORE_ROOT/data/caddy_config:/config
#   portainer:
#     image: portainer/portainer-ce:latest
#     container_name: portainer
#     restart: unless-stopped
#     ports:
#       - "9000:9000"
#     volumes:
#       - /var/run/docker.sock:/var/run/docker.sock
#       - $CORE_ROOT/data/portainer:/data
# EOF

        if [[ "$ENABLE_PIHOLE" == true ]]; then
            run_cmd bash -c "cat >> $CORE_COMPOSE" <<EOF

  pihole:
    image: pihole/pihole:latest
    container_name: pihole
    restart: unless-stopped
    ports:
      - "53:53/tcp"
      - "53:53/udp"
      - "8080:80"
    environment:
      TZ: "UTC"
      WEBPASSWORD: "changeme"
    volumes:
      - $CORE_ROOT/data/pihole/etc-pihole:/etc/pihole
      - $CORE_ROOT/data/pihole/etc-dnsmasq.d:/etc/dnsmasq.d
EOF

            log_manifest "Enabled Pi-hole in core stack"
        fi

        log_manifest "Created core Docker stack"
    else
        echo "Core docker-compose already exists"
    fi

    # ---------------------------------------
    # External Apps Storage
    # ---------------------------------------
    if [[ -f "$BASE_DIR/mount_point" ]]; then
        BASE_STORAGE=$(cat "$BASE_DIR/mount_point")
        APPS_ROOT="$BASE_STORAGE/docker/apps"

        run_cmd mkdir -p "$APPS_ROOT"

        APPS_COMPOSE="$APPS_ROOT/docker-compose.yml"

        if [[ ! -f "$APPS_COMPOSE" ]]; then
            run_cmd bash -c "cat > $APPS_COMPOSE" <<EOF
version: "3.8"

services:
  # Add apps like:
  # audiobookshelf:
  # immich:
  # syncthing:
EOF

            log_manifest "Created apps Docker stack at $APPS_ROOT"
        fi
    else
        echo "No external storage detected. Skipping apps stack."
    fi

    # ---------------------------------------
    # Build CaddyFile
    # ---------------------------------------
    CADDYFILE="$CORE_ROOT/Caddyfile"

    if [[ ! -f "$CADDYFILE" ]]; then
        run_cmd bash -c "cat > $CADDYFILE" <<EOF
    {
        auto_https off
    }

    # Default landing page
    :80 {
        respond "Caddy is running"
    }

    # Portainer
    portainer.$BASE_DOMAIN {
        reverse_proxy portainer:9000
    }
EOF
        log_manifest "Created Caddyfile"
        if [[ "$ENABLE_PIHOLE" == true ]]; then
            run_cmd bash -c "cat > $CADDYFILE" <<EOF
    # PiHole
    pihole.$BASE_DOMAIN {
        reverse_proxy pihole:80
    }
EOF
        fi
    fi

    # ---------------------------------------
    # Start core stack
    # ---------------------------------------
    run_cmd docker compose -f "$CORE_COMPOSE" up -d

    echo "Docker setup complete"
    echo "Portainer: http://<your-ip>:9000"
}

setup_backup() {
    if [[ -f "$BASE_DIR/mount_point" ]]; then
        BASE_SHARE=$(cat "$BASE_DIR/mount_point")
    else
        echo "No mount point found. Skipping backup setup."
        return
    fi

    BACKUP_DIR="$BASE_SHARE/backups/thehold"
    BACKUP_SCRIPT="/usr/local/bin/hold-backup.sh"

    cat <<EOF >"$BACKUP_SCRIPT"
#!/usr/bin/env bash

BACKUP_DIR="$BACKUP_DIR"
MANIFEST_FILE="$MANIFEST"

mkdir -p "\$BACKUP_DIR"

while read -r FILE; do
    [[ "\$FILE" =~ ^#.*$ ]] && continue
    [[ ! -e "\$FILE" ]] && continue

    DEST="\$BACKUP_DIR\$FILE"
    mkdir -p "\$(dirname "\$DEST")"
    cp -au "\$FILE" "\$DEST"
done < "\$MANIFEST_FILE"

echo "Backup completed at \$(date)."
EOF

    chmod +x "$BACKUP_SCRIPT"

    echo "Backup script created: $BACKUP_SCRIPT"
}

setup_tailscale() {
    run_cmd bash -c "curl -fsSL https://tailscale.com/install.sh | sh"
    run_cmd tailscale up
    echo "Tailscale installed and connected."
}

# setup_dashboard() 
# {}
# ---------------------------------------
# Execution
# ---------------------------------------

run_phase "Base System Setup" setup_base
run_phase "Storage Setup" setup_storage
run_phase "Samba Setup" setup_samba
run_phase "Docker Setup" setup_docker
run_phase "Tailscale Setup" setup_tailscale
run_phase "Backup Setup" setup_backup
#run_phase "Dashboard Setup" setup_dashboard
echo ""
echo "Setup complete."
echo "Manifest: $MANIFEST"
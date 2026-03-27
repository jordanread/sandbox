#!/usr/bin/env bash
set -e

THEHOLD_ROOT="/opt/thehold"
MEDIA_ROOT="$THEHOLD_ROOT/media"
CORE_ROOT="$THEHOLD_ROOT/core"
TW_ROOT="/mnt/20tb/TiddlyWiki"

echo "======================================="
echo "   TheHold Full Setup 🚀"
echo "======================================="

USER_NAME=$(whoami)

# ---------------------------------------
# Helper function
# ---------------------------------------
confirm() {
    read -p "$1 [y/N]: " RESP
    case "$RESP" in
        [yY][eE][sS]|[yY]) return 0 ;;
        *) return 1 ;;
    esac
}

# ---------------------------------------
# PHASE 1: Core System Setup
# ---------------------------------------
if confirm "Phase 1: Core System Setup?"; then
    echo "---- Timezone Setup ----"
    CURRENT_TZ=$(timedatectl show --property=Timezone --value 2>/dev/null || echo "Unknown")
    DETECTED_TZ=$(curl -s https://ipapi.co/timezone || echo "Unknown")
    echo "Current system timezone : $CURRENT_TZ"
    echo "Detected via IP         : $DETECTED_TZ (may reflect VPN exit node)"
    echo "Options: 1) Detected 2) Keep current 3) Enter manually"
    read -p "Select option [1-3]: " TZ_OPTION
    case $TZ_OPTION in
      1) SELECTED_TZ=$DETECTED_TZ ;;
      2) SELECTED_TZ=$CURRENT_TZ ;;
      3) echo "Listing timezones:"; timedatectl list-timezones | less; read -p "Enter timezone: " SELECTED_TZ ;;
      *) SELECTED_TZ=$CURRENT_TZ ;;
    esac
    echo "Setting timezone to: $SELECTED_TZ"
    sudo timedatectl set-timezone "$SELECTED_TZ"

    echo "---- Base Packages ----"
    sudo apt update && sudo apt full-upgrade -y
    sudo apt install -y curl wget git vim htop ufw lsb-release ca-certificates gnupg samba

    echo "---- Docker ----"
    curl -fsSL https://get.docker.com | sudo sh
    sudo usermod -aG docker $USER_NAME
    newgrp docker

    echo "---- Directory Structure ----"
    sudo mkdir -p "$THEHOLD_ROOT"/{core,media,data}
    sudo chown -R $USER_NAME:$USER_NAME "$THEHOLD_ROOT"

    echo "---- Drive Setup ----"
    lsblk -f
    read -p "Enter UUID of external drive (or leave blank to skip): " DRIVE_UUID
    if [[ -n "$DRIVE_UUID" ]]; then
        sudo mkdir -p /mnt/20tb
        echo "UUID=$DRIVE_UUID /mnt/20tb ext4 defaults,noatime,nofail 0 2" | sudo tee -a /etc/fstab
        sudo mount -a || true
        mountpoint -q /mnt/20tb && echo "Drive mounted." || echo "WARNING: Drive not mounted."
    fi

    echo "---- Firewall ----"
    sudo ufw allow ssh
    sudo ufw allow 80/tcp
    sudo ufw allow 53
    sudo ufw allow 445/tcp
    sudo ufw allow 137:138/udp
    sudo ufw --force enable
fi

# ---------------------------------------
# PHASE 2: Media Stack + TiddlyWiki
# ---------------------------------------
if confirm "Phase 2: Media Stack + TiddlyWiki?"; then
    echo "---- Core Docker Compose ----"
    mkdir -p "$CORE_ROOT"
    cat <<EOF > "$CORE_ROOT/docker-compose.yml"
services:

  pihole:
    image: pihole/pihole:latest
    container_name: pihole
    restart: unless-stopped
    ports:
      - '192.168.8.10:53:53/tcp'
      - '192.168.8.10:53:53/udp'
      - '127.0.0.1:8080:80'
    environment:
      TZ: '$SELECTED_TZ'
      WEBPASSWORD: ''
      PIHOLE_DNS_: '1.1.1.1;1.0.0.1'
      DNSMASQ_LISTENING: 'all'
    volumes:
      - $THEHOLD_ROOT/data/pihole/etc-pihole:/etc/pihole
      - $THEHOLD_ROOT/data/pihole/etc-dnsmasq:/etc/dnsmasq.d
    cap_add:
      - NET_ADMIN

  portainer:
    image: portainer/portainer-ce:latest
    container_name: portainer
    restart: unless-stopped
    ports:
      - '127.0.0.1:9000:9000'
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock
      - $THEHOLD_ROOT/data/portainer:/data
EOF

    docker compose -f "$CORE_ROOT/docker-compose.yml" up -d

    echo "---- Media Docker Compose ----"
    mkdir -p "$MEDIA_ROOT"
    cat <<EOF > "$MEDIA_ROOT/docker-compose.yml"
services:

  audiobookshelf:
    image: ghcr.io/advplyr/audiobookshelf:latest
    container_name: audiobookshelf
    restart: unless-stopped
    ports:
      - '127.0.0.1:8096:80'
    volumes:
      - /mnt/20tb/AudioBooks:/audiobooks
      - /mnt/20tb/Backups/audiobookshelf/config:/config
      - /mnt/20tb/Backups/audiobookshelf/metadata:/metadata

  calibre-web:
    image: lscr.io/linuxserver/calibre-web:latest
    container_name: calibre-web
    restart: unless-stopped
    ports:
      - '127.0.0.1:8083:8083'
    environment:
      PUID: '1000'
      PGID: '1000'
      TZ: '$SELECTED_TZ'
    volumes:
      - /mnt/20tb/Backups/calibre-web/config:/config
      - /mnt/20tb/EBooks:/books
EOF

    # Systemd service
    sudo tee /etc/systemd/system/thehold-media.service > /dev/null <<EOF
[Unit]
Description=TheHold Media Stack
RequiresMountsFor=/mnt/20tb
After=docker.service

[Service]
Type=oneshot
WorkingDirectory=$MEDIA_ROOT
ExecStart=/usr/bin/docker compose up -d
ExecStop=/usr/bin/docker compose down
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

    sudo systemctl daemon-reload
    sudo systemctl enable thehold-media
    mountpoint -q /mnt/20tb && sudo systemctl start thehold-media || echo "Media drive not mounted — skipping media stack startup."

    echo "---- TiddlyWiki Setup ----"
    mkdir -p "$THEHOLD_ROOT/tiddlywiki"
    cat <<'EOF' > "$THEHOLD_ROOT/tiddlywiki/Dockerfile"
FROM node:18-alpine
RUN npm install -g tiddlywiki
WORKDIR /wiki
CMD ["tiddlywiki", "/wiki", "--listen", "host=0.0.0.0", "port=8080"]
EOF

    cat <<'EOF' > "$THEHOLD_ROOT/tiddlywiki/run-tw.sh"
#!/usr/bin/env bash
set -e
TW_ROOT=${TW_ROOT:-/mnt/20tb/TiddlyWiki}
BASE_PORT=${BASE_PORT:-8088}
if ! docker image inspect thehold/tiddlywiki:latest > /dev/null 2>&1; then
    echo "Building TiddlyWiki image..."
    docker build -t thehold/tiddlywiki:latest "$TW_ROOT"
fi
PORT=$BASE_PORT
find "$TW_ROOT" -mindepth 1 -maxdepth 2 -type f -name "tiddlywiki.info" | while read INFO_FILE; do
    WIKI_DIR=$(dirname "$INFO_FILE")
    NAME=$(basename "$WIKI_DIR" | tr '[:upper:]' '[:lower:]')
    if docker ps -a --format '{{.Names}}' | grep -qw "tw-$NAME"; then
        echo "Container tw-$NAME already exists, skipping..."
    else
        echo "Starting wiki: $NAME on port $PORT"
        docker run -d \
            --name "tw-$NAME" \
            -v "$WIKI_DIR:/wiki" \
            -p "$PORT:8080" \
            thehold/tiddlywiki:latest
    fi
    PORT=$((PORT+1))
done
EOF
    chmod +x "$THEHOLD_ROOT/tiddlywiki/run-tw.sh"
    echo "Run '/opt/thehold/tiddlywiki/run-tw.sh' to start all TiddlyWiki instances."
fi

# ---------------------------------------
# PHASE 3: Caddy Reverse Proxy (stub)
# ---------------------------------------
if confirm "Phase 3: Caddy Reverse Proxy?"; then
    echo "---- Placeholder: Caddy Setup ----"
    echo "You can add Caddyfile and certificates here later."
fi

# ---------------------------------------
# PHASE 4: MOTD + caching (optional)
# ---------------------------------------
if confirm "Phase 4: MOTD + Caching?"; then
    echo "---- Placeholder: MOTD ----"
    echo "Will implement timezone, uptime, and media info display here."
fi

echo ""
echo "======================================="
echo " TheHold Full Setup Complete ✅"
echo "======================================="

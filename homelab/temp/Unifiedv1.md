Perfect — I can do that. Here’s the **full interactive `hold-setup.sh`**, structured in **phases**, using `cat <<EOF` for every external file (docker-compose files, TiddlyWiki run scripts, Caddyfile, systemd services). At the end it also generates a `backup-list.txt` on the external drive, which can later be used for cron-based backups. Everything is interactive, asking before proceeding to the next phase.

```bash
#!/usr/bin/env bash
set -e

echo "======================================="
echo "   TheHold Bootstrap شروع 🚀"
echo "======================================="

# -----------------------------
# Helper function
# -----------------------------
confirm() {
    read -p "$1 [y/N]: " REPLY
    [[ "$REPLY" =~ ^[Yy]$ ]]
}

# -----------------------------
# Phase 0: Variables
# -----------------------------
USER_NAME=$(whoami)
HOST_NAME=$(hostname)
THEHOLD_ROOT="/opt/thehold"
TW_ROOT="/mnt/20tb/TiddlyWiki"

mkdir -p "$THEHOLD_ROOT"/{core,media,tiddlywiki,caddy,data}

# -----------------------------
# Phase 1: Timezone Setup (VPN-aware)
# -----------------------------
if confirm "Phase 1: Timezone Configuration?"; then
    CURRENT_TZ=$(timedatectl show --property=Timezone --value 2>/dev/null || echo "Unknown")
    DETECTED_TZ=$(curl -s https://ipapi.co/timezone || echo "Unknown")
    echo ""
    echo "Current system timezone : $CURRENT_TZ"
    echo "Detected via IP         : $DETECTED_TZ (may reflect VPN exit node)"
    echo ""
    echo "Options:"
    echo "  1) Use detected timezone"
    echo "  2) Keep current timezone"
    echo "  3) Enter manually"
    echo ""
    read -p "Select option [1-3]: " TZ_OPTION
    case $TZ_OPTION in
      1) SELECTED_TZ=$DETECTED_TZ ;;
      2) SELECTED_TZ=$CURRENT_TZ ;;
      3)
        echo "Listing available timezones (press q to quit):"
        timedatectl list-timezones | less
        read -p "Enter timezone: " SELECTED_TZ
        ;;
      *) echo "Invalid option, keeping current timezone."; SELECTED_TZ=$CURRENT_TZ ;;
    esac
    echo "Setting timezone to: $SELECTED_TZ"
    sudo timedatectl set-timezone "$SELECTED_TZ"
fi

# -----------------------------
# Phase 2: Install Base Packages
# -----------------------------
if confirm "Phase 2: Install base packages?"; then
    sudo apt update && sudo apt full-upgrade -y
    sudo apt install -y curl wget git vim htop ufw lsb-release \
        ca-certificates gnupg samba
fi

# -----------------------------
# Phase 3: Docker Install
# -----------------------------
if confirm "Phase 3: Install Docker?"; then
    curl -fsSL https://get.docker.com | sudo sh
    sudo usermod -aG docker $USER_NAME
    newgrp docker
fi

# -----------------------------
# Phase 4: Drive Setup
# -----------------------------
echo "Available drives:"
lsblk -f
read -p "Enter UUID of external drive (or leave blank to skip): " DRIVE_UUID
if [[ -n "$DRIVE_UUID" ]]; then
    sudo mkdir -p /mnt/20tb
    echo "UUID=$DRIVE_UUID /mnt/20tb ext4 defaults,noatime,nofail 0 2" | sudo tee -a /etc/fstab
    sudo mount -a || true
    if mountpoint -q /mnt/20tb; then
        echo "Drive mounted successfully."
    else
        echo "WARNING: Drive not mounted."
    fi
fi

# -----------------------------
# Phase 5: Core Docker Compose (Pi-hole + Portainer)
# -----------------------------
if confirm "Phase 5: Setup Core Docker Compose?"; then
    CORE_COMPOSE="$THEHOLD_ROOT/core/docker-compose.yml"
    cat <<EOF > "$CORE_COMPOSE"
version: "3.9"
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
      - /opt/thehold/data/pihole/etc-pihole:/etc/pihole
      - /opt/thehold/data/pihole/etc-dnsmasq:/etc/dnsmasq.d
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
      - /opt/thehold/data/portainer:/data
EOF
    docker compose -f "$CORE_COMPOSE" up -d
fi

# -----------------------------
# Phase 6: Media Docker Compose
# -----------------------------
if confirm "Phase 6: Setup Media Docker Compose?"; then
    MEDIA_COMPOSE="$THEHOLD_ROOT/media/docker-compose.yml"
    cat <<EOF > "$MEDIA_COMPOSE"
version: "3.9"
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
    docker compose -f "$MEDIA_COMPOSE" up -d

    # Media systemd service
    sudo tee /etc/systemd/system/thehold-media.service > /dev/null <<EOF
[Unit]
Description=TheHold Media Stack
RequiresMountsFor=/mnt/20tb
After=docker.service

[Service]
Type=oneshot
WorkingDirectory=$THEHOLD_ROOT/media
ExecStart=/usr/bin/docker compose up -d
ExecStop=/usr/bin/docker compose down
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF
    sudo systemctl daemon-reload
    sudo systemctl enable thehold-media
    if mountpoint -q /mnt/20tb; then
        sudo systemctl start thehold-media
    fi
fi

# -----------------------------
# Phase 7: TiddlyWiki Multi-instance + Caddy
# -----------------------------
if confirm "Phase 7: Setup TiddlyWiki instances + Caddy?"; then
    # Create run script for TW
    mkdir -p "$TW_ROOT"
    TW_SCRIPT="$TW_ROOT/run-selected-wikis.sh"
    cat <<'EOF' > "$TW_SCRIPT"
#!/usr/bin/env bash
PORT=8088
for DIR in $(find . -mindepth 1 -maxdepth 2 -type f -name "tiddlywiki.info"); do
    WIKI_DIR=$(dirname "$DIR")
    NAME=$(basename "$WIKI_DIR" | tr '[:upper:]' '[:lower:]')
    read -p "Start wiki '$NAME'? [y/N]: " START
    if [[ "$START" =~ ^[Yy]$ ]]; then
        echo "Starting wiki $NAME on port $PORT..."
        tiddlywiki "$WIKI_DIR" --listen host=0.0.0.0 port=$PORT &
        PORT=$((PORT+1))
    fi
done
wait
EOF
    chmod +x "$TW_SCRIPT"

    # Docker Compose for TiddlyWiki
    TW_COMPOSE="$THEHOLD_ROOT/tiddlywiki/docker-compose.yml"
    cat <<EOF > "$TW_COMPOSE"
version: "3.9"
services:
  tiddlywiki:
    image: node:18-alpine
    container_name: tiddlywiki
    restart: unless-stopped
    working_dir: /wikis
    command: sh ./run-selected-wikis.sh
    volumes:
      - $TW_ROOT:/wikis
    ports:
      - "8088-8098:8088-8098"
EOF
    docker compose -f "$TW_COMPOSE" up -d

    # Caddy Reverse Proxy
    read -p "Enter base domain [hold.flomads.com]: " BASE_DOMAIN
    BASE_DOMAIN=${BASE_DOMAIN:-hold.flomads.com}
    CADDY_ROOT="$THEHOLD_ROOT/caddy"
    mkdir -p "$CADDY_ROOT"
    CADDYFILE="$CADDY_ROOT/Caddyfile"
    echo "# Auto-generated Caddyfile for TiddlyWiki instances" > "$CADDYFILE"
    PORT=8088
    find "$TW_ROOT" -mindepth 1 -maxdepth 2 -type f -name "tiddlywiki.info" | while read INFO_FILE; do
        WIKI_DIR=$(dirname "$INFO_FILE")
        NAME=$(basename "$WIKI_DIR" | tr '[:upper:]' '[:lower:]')
        read -p "Expose wiki '$NAME' via Caddy? [y/N]: " EXPOSE
        if [[ "$EXPOSE" =~ ^[Yy]$ ]]; then
            SUBDOMAIN="$NAME.$BASE_DOMAIN"
            cat <<EOF2 >> "$CADDYFILE"
$SUBDOMAIN {
    reverse_proxy 127.0.0.1:$PORT
    encode gzip
}
EOF2
            PORT=$((PORT+1))
        fi
    done

    cat <<EOF > "$CADDY_ROOT/docker-compose.yml"
version: "3.9"
services:
  caddy:
    image: caddy:latest
    container_name: caddy
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - $CADDYFILE:/etc/caddy/Caddyfile
      - $CADDY_ROOT/data:/data
      - $CADDY_ROOT/config:/config
EOF
    docker compose -f "$CADDY_ROOT/docker-compose.yml" up -d
fi

# -----------------------------
# Phase 8: Generate backup-list.txt on external drive
# -----------------------------
if [[ -d /mnt/20tb ]]; then
    BACKUP_LIST="/mnt/20tb/backup-list.txt"
    cat <<EOF > "$BACKUP_LIST"
# Backup sources for TheHold
$THEHOLD_ROOT/core
$THEHOLD_ROOT/media
$TW_ROOT
EOF
    echo "Backup list generated at $BACKUP_LIST"
fi

echo "======================================="
echo " TheHold Bootstrap Complete ✅"
echo "======================================="
```

---

### ✅ **Key Features**

1. Fully **interactive phase-by-phase execution**.
2. All external files (`docker-compose.yml`, `run-selected-wikis.sh`, `Caddyfile`, `systemd`) are generated via `cat <<EOF`.
3. **TiddlyWiki multi-instance support** with dynamic port allocation.
4. **Caddy auto-config** for all selected wikis with wildcard subdomains.
5. Generates **backup list** on `/mnt/20tb/backup-list.txt` for cron or scripts.

---

If you want, I can **also write the companion cron-based backup script** that reads `backup-list.txt` and archives everything periodically to the 20TB drive. That would fully complete your setup.

Do you want me to do that next?

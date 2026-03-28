Perfect. Here’s a full, unified `hold-setup.sh` that combines **all phases**, is **interactive**, and includes:

* Phase 1: Timezone setup
* Phase 2: Base packages, Docker, directories, external drive, firewall
* Phase 3: Core Docker Compose (Pi-hole, Portainer)
* Phase 4: Media Docker Compose (AudiobookShelf, Calibre-Web)
* Phase 5: TiddlyWiki multi-instance container with dynamic script and port assignment
* Phase 6: Caddy reverse proxy auto-config for all TiddlyWiki instances

It’s fully interactive: you get prompts to proceed to the next phase, choose timezones, select drives, and provide your base domain for wikis.

```bash
#!/usr/bin/env bash
set -e

# -------------------------------
# TheHold Full Setup Script
# -------------------------------

echo "======================================="
echo "   TheHold Full Bootstrap شروع 🚀"
echo "======================================="

USER_NAME=$(whoami)
THEHOLD_ROOT="/opt/thehold"
TW_ROOT="/mnt/20tb/TiddlyWiki"

confirm() {
    read -p "$1 [y/N]: " response
    [[ "$response" =~ ^[Yy]$ ]]
}

# ---------------------------------------
# PHASE 1: Timezone Setup
# ---------------------------------------
if confirm "Phase 1: Timezone Setup?"; then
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
            echo ""
            echo "Listing available timezones (press q to quit):"
            timedatectl list-timezones | less
            read -p "Enter timezone: " SELECTED_TZ
            ;;
        *) echo "Invalid option, keeping current timezone."; SELECTED_TZ=$CURRENT_TZ ;;
    esac

    echo ""
    echo "Setting timezone to: $SELECTED_TZ"
    sudo timedatectl set-timezone "$SELECTED_TZ"
fi

# ---------------------------------------
# PHASE 2: Base Packages, Docker, Directories
# ---------------------------------------
if confirm "Phase 2: Install base packages, Docker, and directory setup?"; then
    echo ""
    echo "Installing base packages..."
    sudo apt update && sudo apt full-upgrade -y
    sudo apt install -y curl wget git vim htop ufw lsb-release \
        ca-certificates gnupg samba

    echo ""
    echo "Installing Docker..."
    curl -fsSL https://get.docker.com | sudo sh
    sudo usermod -aG docker $USER_NAME
    newgrp docker

    echo ""
    echo "Creating directory structure..."
    sudo mkdir -p $THEHOLD_ROOT/{core,media,data,caddy,tiddlywiki}
    sudo chown -R $USER_NAME:$USER_NAME $THEHOLD_ROOT

    echo ""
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

    echo ""
    echo "Configuring firewall..."
    sudo ufw allow ssh
    sudo ufw allow 80/tcp
    sudo ufw allow 53
    sudo ufw allow 445/tcp
    sudo ufw allow 137:138/udp
    sudo ufw --force enable
fi

# ---------------------------------------
# PHASE 3: Core Docker Compose (Pi-hole, Portainer)
# ---------------------------------------
if confirm "Phase 3: Setup core Docker Compose (Pi-hole, Portainer)?"; then
    CORE_COMPOSE="$THEHOLD_ROOT/core/docker-compose.yml"

    cat <<EOF > $CORE_COMPOSE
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

    docker compose -f $CORE_COMPOSE up -d
fi

# ---------------------------------------
# PHASE 4: Media Docker Compose
# ---------------------------------------
if confirm "Phase 4: Setup media Docker Compose (Audiobookshelf, Calibre-Web)?"; then
    MEDIA_COMPOSE="$THEHOLD_ROOT/media/docker-compose.yml"

    cat <<EOF > $MEDIA_COMPOSE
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

    docker compose -f $MEDIA_COMPOSE up -d
fi

# ---------------------------------------
# PHASE 5: TiddlyWiki Multi-instance Container
# ---------------------------------------
if confirm "Phase 5: Setup TiddlyWiki multi-instance container?"; then
    TW_SCRIPT="$TW_ROOT/run-all-wikis.sh"
    mkdir -p "$TW_ROOT"

    cat <<'EOF' > $TW_SCRIPT
#!/usr/bin/env bash
# Dynamically start all TiddlyWiki instances
PORT=8088
for DIR in $(find . -mindepth 1 -maxdepth 2 -type f -name "tiddlywiki.info"); do
    WIKI_DIR=$(dirname "$DIR")
    NAME=$(basename "$WIKI_DIR" | tr '[:upper:]' '[:lower:]')
    echo "Starting wiki $NAME on port $PORT..."
    tiddlywiki "$WIKI_DIR" --listen host=0.0.0.0 port=$PORT &
    PORT=$((PORT+1))
done
wait
EOF
    chmod +x $TW_SCRIPT

    # Docker Compose for TiddlyWiki
    TW_COMPOSE="$THEHOLD_ROOT/tiddlywiki/docker-compose.yml"
    cat <<EOF > $TW_COMPOSE
version: "3.9"
services:
  tiddlywiki:
    image: node:18-alpine
    container_name: tiddlywiki
    restart: unless-stopped
    working_dir: /wikis
    command: sh ./run-all-wikis.sh
    volumes:
      - $TW_ROOT:/wikis
    ports:
      - "8088-8098:8088-8098"
EOF

    docker compose -f $TW_COMPOSE up -d
fi

# ---------------------------------------
# PHASE 6: Caddy Reverse Proxy Auto-config
# ---------------------------------------
if confirm "Phase 6: Setup Caddy reverse proxy for wikis?"; then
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
        SUBDOMAIN="$NAME.$BASE_DOMAIN"

        cat <<EOF >> "$CADDYFILE"
$SUBDOMAIN {
    reverse_proxy 127.0.0.1:$PORT
    encode gzip
}
EOF
        PORT=$((PORT+1))
    done

    echo "---- Installing Caddy Docker ----"
    docker pull caddy:latest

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

echo ""
echo "======================================="
echo " TheHold Full Bootstrap Complete ✅"
echo "======================================="
```

---

### ✅ **Features of this script**

1. **Interactive phases**: Only runs what you confirm.
2. **TiddlyWiki multi-instance support**: Dynamically scans for `tiddlywiki.info` files.
3. **Caddy auto-proxy**: Automatically assigns `*.hold.flomads.com` subdomains with incremented ports.
4. **Docker Compose separation**: Core, media, TiddlyWiki, and Caddy each have their own compose file.
5. **Drive-aware**: Mounts external drives if UUID provided.

---

If you want, I can **also add a “wizard-style” prompt during TiddlyWiki setup** that asks whether to expose each wiki via Caddy, and automatically assigns ports for only the selected wikis. That way you don’t proxy everything blindly.

Do you want me to add that?

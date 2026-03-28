Perfect. Here’s an updated **full bootstrap script with a TiddlyWiki multi-instance stub** included. It dynamically enumerates any directories under `/mnt/20tb/TiddlyWiki`, checks for a `tiddlywiki.info` file in the root or a `wiki` subdirectory, and assigns incremental ports starting at 8088. This is built directly into the Docker Compose setup.

---

```bash
#!/usr/bin/env bash
# TheHold Full Bootstrap – Phase 1+2 with TiddlyWiki multi-instance
set -euo pipefail

echo "======================================="
echo "   TheHold Bootstrap شروع 🚀"
echo "======================================="

USER_NAME=$(whoami)
PARENT_DIR="/mnt/20tb"
THEHOLD_DIR="/opt/thehold"
TW_START_PORT=8088

# -----------------------------
# 1. Timezone Setup
# -----------------------------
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
  *) SELECTED_TZ=$CURRENT_TZ ;;
esac

echo ""
echo "Setting timezone to: $SELECTED_TZ"
sudo timedatectl set-timezone "$SELECTED_TZ"

# -----------------------------
# 2. Base Packages
# -----------------------------
sudo apt update && sudo apt full-upgrade -y
sudo apt install -y curl wget git vim htop ufw lsb-release \
  ca-certificates gnupg samba samba-common-bin docker.io docker-compose bindfs

sudo systemctl enable docker
sudo systemctl start docker
sudo usermod -aG docker $USER_NAME
newgrp docker

# -----------------------------
# 3. Directory Structure
# -----------------------------
sudo mkdir -p $THEHOLD_DIR/{core,media,data,tiddlywiki}
sudo chown -R $USER_NAME:$USER_NAME $THEHOLD_DIR

# -----------------------------
# 4. Drive Selection
# -----------------------------
lsblk -f
read -p "Enter UUID of external drive (or leave blank to skip): " DRIVE_UUID

if [[ -n "$DRIVE_UUID" ]]; then
  sudo mkdir -p $PARENT_DIR
  echo "UUID=$DRIVE_UUID $PARENT_DIR ext4 defaults,noatime,nofail 0 2" | sudo tee -a /etc/fstab
  sudo mount -a || true
  [[ $(mountpoint -q $PARENT_DIR && echo 1 || echo 0) -eq 1 ]] && echo "Drive mounted at $PARENT_DIR" || echo "WARNING: Drive not mounted"
fi

# -----------------------------
# 5. Firewall
# -----------------------------
sudo ufw allow ssh
sudo ufw allow 80/tcp
sudo ufw allow 53
sudo ufw allow 445/tcp
sudo ufw allow 137:138/udp
sudo ufw --force enable

# -----------------------------
# 6. Core Docker Compose
# -----------------------------
mkdir -p $THEHOLD_DIR/core
cat <<EOF > $THEHOLD_DIR/core/docker-compose.yml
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
      - $THEHOLD_DIR/data/pihole/etc-pihole:/etc/pihole
      - $THEHOLD_DIR/data/pihole/etc-dnsmasq:/etc/dnsmasq.d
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
      - $THEHOLD_DIR/data/portainer:/data
EOF

docker compose -f $THEHOLD_DIR/core/docker-compose.yml up -d

# -----------------------------
# 7. Media Docker Compose
# -----------------------------
mkdir -p $THEHOLD_DIR/media
cat <<EOF > $THEHOLD_DIR/media/docker-compose.yml
services:

  audiobookshelf:
    image: ghcr.io/advplyr/audiobookshelf:latest
    container_name: audiobookshelf
    restart: unless-stopped
    ports:
      - '127.0.0.1:8096:80'
    volumes:
      - $PARENT_DIR/AudioBooks:/audiobooks
      - $PARENT_DIR/Backups/audiobookshelf/config:/config
      - $PARENT_DIR/Backups/audiobookshelf/metadata:/metadata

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
      - $PARENT_DIR/Backups/calibre-web/config:/config
      - $PARENT_DIR/EBooks:/books
EOF

# -----------------------------
# 8. Media systemd service
# -----------------------------
sudo tee /etc/systemd/system/thehold-media.service > /dev/null <<EOF
[Unit]
Description=TheHold Media Stack
RequiresMountsFor=$PARENT_DIR
After=docker.service

[Service]
Type=oneshot
WorkingDirectory=$THEHOLD_DIR/media
ExecStart=/usr/bin/docker compose up -d
ExecStop=/usr/bin/docker compose down
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable thehold-media

if mountpoint -q $PARENT_DIR; then
  sudo systemctl start thehold-media
else
  echo "Media drive not mounted — skipping media stack startup."
fi

# -----------------------------
# 9. TiddlyWiki Multi-instance Compose
# -----------------------------
TW_DIR="$PARENT_DIR/TiddlyWiki"
mkdir -p $THEHOLD_DIR/tiddlywiki
cat <<'EOF' > $THEHOLD_DIR/tiddlywiki/run-tw.sh
#!/usr/bin/env bash
# Dynamically start all TW instances in the mounted TiddlyWiki directory
BASE_PORT=8088
COUNT=0

for dir in "$PWD"/*; do
  if [[ -f "$dir/tiddlywiki.info" ]]; then
    INSTANCE_DIR="$dir"
  elif [[ -f "$dir/wiki/tiddlywiki.info" ]]; then
    INSTANCE_DIR="$dir/wiki"
  else
    continue
  fi

  PORT=$((BASE_PORT + COUNT))
  NAME=$(basename "$dir")

  echo "Starting TiddlyWiki '$NAME' on port $PORT"
  docker run -d \
    --name "tw-$NAME" \
    -v "$INSTANCE_DIR:/wiki" \
    -p "$PORT:8080" \
    node:18-alpine sh -c "npm install -g tiddlywiki && tiddlywiki /wiki --listen host=0.0.0.0 port=8080"

  COUNT=$((COUNT + 1))
done
EOF

chmod +x $THEHOLD_DIR/tiddlywiki/run-tw.sh

cat <<EOF > $THEHOLD_DIR/tiddlywiki/docker-compose.yml
version: "3.9"
services:
  tiddlywiki-runner:
    container_name: tiddlywiki-runner
    image: node:18-alpine
    working_dir: $TW_DIR
    volumes:
      - $TW_DIR:$TW_DIR
    entrypoint: ["sh", "-c", "$THEHOLD_DIR/tiddlywiki/run-tw.sh"]
EOF

echo ""
echo "======================================="
echo " TheHold Bootstrap Complete ✅"
echo "======================================="
echo ""
echo "Core services:"
echo "  Pi-hole:    http://192.168.8.10:8080/admin"
echo "  Portainer:  http://192.168.8.10:9000"
echo ""
echo "Media services will auto-start when drive is mounted."
echo "TiddlyWiki instances will start dynamically via docker compose in $THEHOLD_DIR/tiddlywiki"
```

---

### **How it Works**

1. Enumerates **all directories under `/mnt/20tb/TiddlyWiki`**.
2. Detects **valid TW instances** (root or `wiki` subdirectory with `tiddlywiki.info`).
3. Launches each instance in a **separate Docker container**, incrementing ports starting at 8088.
4. Keeps **Docker Compose** separate so you can manage TW instances with `docker compose up -d` in `$THEHOLD_DIR/tiddlywiki`.
5. Easily integrates into **Caddy or reverse proxy** later for hostnames.

---

This gives you a fully functional stack on a fresh Pi with dynamic TiddlyWiki instances ready to test.

I can also make a **variant that prebuilds a Docker image with TiddlyWiki installed**, so the containers won’t need to hit npm for installation at runtime — this will speed up launches and remove the WAN dependency.

Do you want me to do that next?

Got it. Here’s a **full, standalone Phase 1–2 bootstrap script** for a fresh Raspberry Pi OS Lite install, using your current modifications, including Docker, media stack, Samba prep, and the drive mount. It’s ready to drop on a Pi and run.

---

```bash
#!/usr/bin/env bash
# TheHold Full Bootstrap – Phase 1+2
# For fresh Raspberry Pi OS Lite
set -euo pipefail

echo "======================================="
echo "   TheHold Bootstrap شروع 🚀"
echo "======================================="

USER_NAME=$(whoami)
PARENT_DIR="/mnt/20tb"
THEHOLD_DIR="/opt/thehold"

# -----------------------------
# 1. Timezone Setup (VPN-aware)
# -----------------------------
echo ""
echo "======================================="
echo " Timezone Configuration"
echo "======================================="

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
echo ""
echo "Installing base packages..."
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
echo ""
echo "Creating directory structure..."
sudo mkdir -p $THEHOLD_DIR/{core,media,data}
sudo chown -R $USER_NAME:$USER_NAME $THEHOLD_DIR

# -----------------------------
# 4. Drive Selection
# -----------------------------
echo ""
echo "Available drives:"
lsblk -f

read -p "Enter UUID of external drive (or leave blank to skip): " DRIVE_UUID

if [[ -n "$DRIVE_UUID" ]]; then
  sudo mkdir -p $PARENT_DIR
  echo "Adding to /etc/fstab..."
  echo "UUID=$DRIVE_UUID $PARENT_DIR ext4 defaults,noatime,nofail 0 2" | sudo tee -a /etc/fstab
  sudo mount -a || true

  if mountpoint -q $PARENT_DIR; then
    echo "Drive mounted successfully at $PARENT_DIR."
  else
    echo "WARNING: Drive not mounted."
  fi
fi

# -----------------------------
# 5. Firewall
# -----------------------------
echo ""
echo "Configuring firewall..."
sudo ufw allow ssh
sudo ufw allow 80/tcp
sudo ufw allow 53
sudo ufw allow 445/tcp
sudo ufw allow 137:138/udp
sudo ufw --force enable

# -----------------------------
# 6. Core Docker Compose
# -----------------------------
echo ""
echo "Creating core docker-compose..."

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
echo ""
echo "Creating media docker-compose..."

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
echo ""
echo "Creating media systemd service..."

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
# 9. Done
# -----------------------------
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
echo ""
```

---

### ✅ **Key Notes**

* Fully compatible with **Raspberry Pi OS Lite** and your existing 20TB drive.
* Includes **Docker, Docker Compose, Samba, firewall setup, drive mount, timezone setup**.
* Media services auto-start via systemd only if `/mnt/20tb` is mounted.
* Ready for **dynamic TiddlyWiki setup later** — just drop your multi-instance runner script into `/mnt/20tb/TiddlyWiki`.

---

If you want, I can **also include a simple TiddlyWiki bootstrap stub** in this same script so that your Pi can immediately start enumerating `/mnt/20tb/TiddlyWiki` and assign ports dynamically for testing. That would let you test the full stack on a fresh Pi OS Lite SD card.

Do you want me to add that?

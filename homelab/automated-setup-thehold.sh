#!/usr/bin/env bash
set -e

echo "======================================="
echo "   TheHold Bootstrap شروع 🚀"
echo "======================================="

USER_NAME=$(whoami)

# ---------------------------------------
# 1. Timezone Setup (VPN-aware)
# ---------------------------------------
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
  1)
    SELECTED_TZ=$DETECTED_TZ
    ;;
  2)
    SELECTED_TZ=$CURRENT_TZ
    ;;
  3)
    echo ""
    echo "Listing available timezones (press q to quit):"
    timedatectl list-timezones | less
    read -p "Enter timezone: " SELECTED_TZ
    ;;
  *)
    echo "Invalid option, keeping current timezone."
    SELECTED_TZ=$CURRENT_TZ
    ;;
esac

echo ""
echo "Setting timezone to: $SELECTED_TZ"
sudo timedatectl set-timezone "$SELECTED_TZ"

# ---------------------------------------
# 2. Install Base Packages
# ---------------------------------------
echo ""
echo "Installing base packages..."
sudo apt update && sudo apt full-upgrade -y
sudo apt install -y \
  curl wget git vim htop ufw lsb-release \
  ca-certificates gnupg samba

# ---------------------------------------
# 3. Docker Install
# ---------------------------------------
echo ""
echo "Installing Docker..."
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker $USER_NAME
newgrp docker

# ---------------------------------------
# 4. Directory Structure
# ---------------------------------------
echo ""
echo "Creating directory structure..."
sudo mkdir -p /opt/thehold/{core,media,data}
sudo chown -R $USER_NAME:$USER_NAME /opt/thehold

# ---------------------------------------
# 5. Drive Selection
# ---------------------------------------
echo ""
echo "Available drives:"
lsblk -f

echo ""
read -p "Enter UUID of external drive (or leave blank to skip): " DRIVE_UUID

if [[ -n "$DRIVE_UUID" ]]; then
  sudo mkdir -p /mnt/20tb

  echo "Adding to /etc/fstab..."
  echo "UUID=$DRIVE_UUID /mnt/20tb ext4 defaults,noatime,nofail 0 2" | sudo tee -a /etc/fstab

  sudo mount -a || true

  if mountpoint -q /mnt/20tb; then
    echo "Drive mounted successfully."
  else
    echo "WARNING: Drive not mounted."
  fi
fi

# ---------------------------------------
# 6. Firewall
# ---------------------------------------
echo ""
echo "Configuring firewall..."
sudo ufw allow ssh
sudo ufw allow 80/tcp
sudo ufw allow 53
sudo ufw allow 445/tcp
sudo ufw allow 137:138/udp
sudo ufw --force enable

# ---------------------------------------
# 7. Core Docker Compose
# ---------------------------------------
echo ""
echo "Creating core docker-compose..."

cat <<EOF > /opt/thehold/core/docker-compose.yml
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

docker compose -f /opt/thehold/core/docker-compose.yml up -d

# ---------------------------------------
# 8. Media Docker Compose
# ---------------------------------------
echo ""
echo "Creating media docker-compose..."

cat <<EOF > /opt/thehold/media/docker-compose.yml
services:

  audiobookshelf:
    image: ghcr.io/advplyr/audiobookshelf:latest
    restart: unless-stopped
    ports:
      - '127.0.0.1:8096:80'
    volumes:
      - /mnt/20tb/AudioBooks:/audiobooks
      - /mnt/20tb/Backups/audiobookshelf/config:/config
      - /mnt/20tb/Backups/audiobookshelf/metadata:/metadata

  calibre-web:
    image: lscr.io/linuxserver/calibre-web:latest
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

  tiddlywiki:
    image: node:18-alpine
    restart: unless-stopped
    working_dir: /wiki
    command: sh -c "npm install -g tiddlywiki && tiddlywiki /wiki --listen host=0.0.0.0 port=8088"
    ports:
      - '127.0.0.1:8088:8088'
    volumes:
      - /mnt/20tb/Documents/TiddlyWiki:/wiki
EOF

################################################
#
#	I have some changes to make to the tiddlywiki container. There is not going to be just a single tiddlywiki, but a lot of them. I will create a script in that directory, and use it in the docker compose.
#
################################################
# ---------------------------------------
# 9. Media systemd service
# ---------------------------------------
echo ""
echo "Creating media systemd service..."

sudo tee /etc/systemd/system/thehold-media.service > /dev/null <<EOF
[Unit]
Description=TheHold Media Stack
RequiresMountsFor=/mnt/20tb
After=docker.service

[Service]
Type=oneshot
WorkingDirectory=/opt/thehold/media
ExecStart=/usr/bin/docker compose up -d
ExecStop=/usr/bin/docker compose down
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable thehold-media

# Start only if mounted
if mountpoint -q /mnt/20tb; then
  sudo systemctl start thehold-media
else
  echo "Media drive not mounted — skipping media stack startup."
fi

# ---------------------------------------
# 10. MOTD Timezone Check
# ---------------------------------------
echo ""
echo "Setting up MOTD timezone checker..."

sudo tee /etc/update-motd.d/99-timezone-check > /dev/null <<'EOF'
#!/bin/bash

CURRENT=$(timedatectl show --property=Timezone --value 2>/dev/null)
DETECTED=$(curl -s https://ipapi.co/timezone 2>/dev/null)

if [ -n "$DETECTED" ] && [ "$CURRENT" != "$DETECTED" ]; then
  echo ""
  echo "⚠ Timezone mismatch detected"
  echo "Configured : $CURRENT"
  echo "Detected   : $DETECTED (via IP, may reflect VPN)"
  echo ""
  echo "If this is due to VPN usage, you can ignore this."
  echo "Otherwise, update with:"
  echo "  sudo timedatectl set-timezone $DETECTED"
fi
EOF

sudo chmod +x /etc/update-motd.d/99-timezone-check

# ---------------------------------------
# DONE
# ---------------------------------------
echo ""
echo "======================================="
echo " TheHold Bootstrap Complete ✅"
echo "======================================="
echo ""
echo "Core services:"
echo "  Pi-hole:    http://192.168.8.10:8080/admin"
echo "  Portainer:  http://192.168.8.10:9000"
echo ""
echo "Next steps:"
echo "  - Set Pi-hole password:"
echo "    docker exec -it pihole pihole -a -p"
echo ""
echo "  - Configure router DNS → 192.168.8.10"
echo "  - Add local DNS records in Pi-hole"
echo ""
echo "Media services will auto-start when drive is mounted."
echo ""

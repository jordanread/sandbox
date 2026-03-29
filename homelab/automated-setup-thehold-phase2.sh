#!/usr/bin/env bash
set -e

echo "======================================="
echo " TheHold Phase 2 Setup 🚀"
echo "======================================="

# ---------------------------------------
# 1. Variables (Interactive) - THIS MIGHT NOT WORK. GOTTA TEST ON CLEAN INSTALL.
# ---------------------------------------
echo ""
read -p "Enter your domain (default: hold.flomads.com): " DOMAIN
DOMAIN=${DOMAIN:-hold.flomads.com}

read -p "Enter Pi IP (default: 192.168.8.10): " PI_IP
PI_IP=${PI_IP:-192.168.8.10}

echo ""
echo "Using domain: $DOMAIN"
echo "Using IP:     $PI_IP"

# ---------------------------------------
# 2. Install Caddy
# ---------------------------------------
echo ""
echo "Installing Caddy..."

sudo apt install -y debian-keyring debian-archive-keyring apt-transport-https curl
curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/gpg.key | \
  sudo gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg

curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt | \
  sudo tee /etc/apt/sources.list.d/caddy-stable.list

sudo apt update
sudo apt install -y caddy

# ---------------------------------------
# 3. Caddyfile
# ---------------------------------------
echo ""
echo "Creating Caddyfile..."

sudo tee /etc/caddy/Caddyfile > /dev/null <<EOF
{
  auto_https off
  admin off
}

audio.$DOMAIN {
  reverse_proxy 127.0.0.1:8096
}

books.$DOMAIN {
  reverse_proxy 127.0.0.1:8083
}

wiki.$DOMAIN {
  reverse_proxy 127.0.0.1:8088
}

pihole.$DOMAIN {
  reverse_proxy 127.0.0.1:8080
}

portainer.$DOMAIN {
  reverse_proxy 127.0.0.1:9000
}

stats.$DOMAIN {
  respond /system "`/usr/local/bin/system-stats.sh`"
}
EOF

sudo caddy validate --config /etc/caddy/Caddyfile
sudo systemctl enable --now caddy

# ---------------------------------------
# 4. System Stats Endpoint
# ---------------------------------------
echo ""
echo "Creating lightweight system stats endpoint..."

sudo tee /usr/local/bin/system-stats.sh > /dev/null <<'EOF'
#!/bin/bash
echo "CPU: $(top -bn1 | grep "Cpu(s)" | awk '{print $2}')"
echo "Mem: $(free -h | awk '/Mem/ {print $3 "/" $2}')"
echo "Uptime: $(uptime -p)"
EOF

sudo chmod +x /usr/local/bin/system-stats.sh

# ---------------------------------------
# 5. Pi-hole API Setup
# ---------------------------------------
echo ""
echo "Configuring Pi-hole DNS records..."

read -p "Enter Pi-hole admin password: " PIHOLE_PASS

PIHOLE_API="http://127.0.0.1:8080/admin/api.php"

add_dns_record () {
  local host=$1
  echo "Adding $host.$DOMAIN → $PI_IP"
  curl -s "$PIHOLE_API?login&password=$PIHOLE_PASS" | grep -o '"token":"[^"]*"' | cut -d'"' -f4 > /tmp/pihole_token

  TOKEN=$(cat /tmp/pihole_token)

  curl -s "$PIHOLE_API?customdns&action=add&ip=$PI_IP&domain=$host.$DOMAIN&auth=$TOKEN" > /dev/null
}

add_dns_record "audio"
add_dns_record "books"
add_dns_record "wiki"
add_dns_record "pihole"
add_dns_record "portainer"
add_dns_record "stats"

echo "DNS records added."

# ---------------------------------------
# 6. Samba Setup
# ---------------------------------------
echo ""
echo "Configuring Samba..."

read -p "Enter Samba username (default: captain): " SMB_USER
SMB_USER=${SMB_USER:-captain}

sudo smbpasswd -a $SMB_USER

sudo tee /etc/samba/smb.conf > /dev/null <<EOF
[global]
 workgroup = WORKGROUP
 server string = TheHoldn
 netbios name = THEHOLD
 security = user
 map to guest = bad user
 dns proxy = no

[Movies]
 path = /mnt/20tb/Movies
 read only = yes
 guest ok = yes
 force user = $SMB_USER

[TV]
 path = /mnt/20tb/TV
 read only = yes
 guest ok = yes
 force user = $SMB_USER

[Music]
 path = /mnt/20tb/Music
 read only = yes
 guest ok = yes
 force user = $SMB_USER

[mediarw]
 path = /mnt/20tb
 read only = no
 guest ok = no
 valid users = $SMB_USER
 force user = $SMB_USER
EOF

sudo systemctl restart smbd nmbd
sudo systemctl enable smbd nmbd


# ---------------------------------------
# IMPORTED: 10. MOTD Timezone Check - PITA to bother during install. Maybe move to phase 3.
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
echo " Phase 2 Complete ✅"
echo "======================================="

echo ""
echo "Test URLs:"
echo "  http://audio.$DOMAIN"
echo "  http://books.$DOMAIN"
echo "  http://wiki.$DOMAIN"
echo "  http://pihole.$DOMAIN"
echo "  http://portainer.$DOMAIN"
echo "  http://stats.$DOMAIN/system"
echo ""
echo "Next:"
echo "  - Set router DNS → $PI_IP"
echo "  - Test from another device"
echo ""

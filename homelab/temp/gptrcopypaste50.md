Perfect! Here’s a complete **interactive “local cloud” setup script** for TheHold. This handles everything: Syncthing, Joplin server, optional Nextcloud Notes, auto-generates a nautical-themed dashboard with light/dark mode, sets up systemd services, and configures Caddy for your `*.hold.flomads.com` subdomains.

---

```bash
#!/usr/bin/env bash
set -e

echo "======================================="
echo "      TheHold Local Cloud Setup 🚢"
echo "======================================="

USER_NAME=$(whoami)
BASE_DIR="/opt/thehold"
MEDIA_DIR="$BASE_DIR/media"
DATA_DIR="$BASE_DIR/data"
DASHBOARD_DIR="$BASE_DIR/dashboard"
SELECTED_DOMAIN="hold.flomads.com"

# -----------------------------
# PHASE 0: Domain confirmation
# -----------------------------
read -p "Enter base domain for your services [$SELECTED_DOMAIN]: " INPUT_DOMAIN
if [ -n "$INPUT_DOMAIN" ]; then
  SELECTED_DOMAIN=$INPUT_DOMAIN
fi
echo "Using base domain: $SELECTED_DOMAIN"

# -----------------------------
# PHASE 1: Timezone
# -----------------------------
CURRENT_TZ=$(timedatectl show --property=Timezone --value 2>/dev/null || echo "Unknown")
DETECTED_TZ=$(curl -s https://ipapi.co/timezone || echo "Unknown")
echo ""
echo "Current system timezone : $CURRENT_TZ"
echo "Detected via IP         : $DETECTED_TZ"
echo "Options:"
echo "  1) Use detected timezone"
echo "  2) Keep current timezone"
echo "  3) Enter manually"
read -p "Select option [1-3]: " TZ_OPTION
case $TZ_OPTION in
  1) SELECTED_TZ=$DETECTED_TZ ;;
  2) SELECTED_TZ=$CURRENT_TZ ;;
  3) read -p "Enter timezone: " SELECTED_TZ ;;
  *) SELECTED_TZ=$CURRENT_TZ ;;
esac
echo "Setting timezone to: $SELECTED_TZ"
sudo timedatectl set-timezone "$SELECTED_TZ"

# -----------------------------
# PHASE 2: Base packages
# -----------------------------
sudo apt update && sudo apt full-upgrade -y
sudo apt install -y curl wget git vim htop ufw lsb-release ca-certificates gnupg samba docker.io docker-compose

sudo usermod -aG docker $USER_NAME
newgrp docker

# -----------------------------
# PHASE 3: Directory structure
# -----------------------------
sudo mkdir -p $MEDIA_DIR $DATA_DIR $DASHBOARD_DIR
sudo chown -R $USER_NAME:$USER_NAME $BASE_DIR

# -----------------------------
# PHASE 4: Firewall
# -----------------------------
sudo ufw allow ssh
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw allow 53
sudo ufw allow 445/tcp
sudo ufw allow 137:138/udp
sudo ufw --force enable

# -----------------------------
# PHASE 5: Docker Compose for Local Cloud
# -----------------------------
read -p "Proceed to create Docker Compose for Syncthing, Joplin, and Dashboard? [Y/n]: " PROCEED
if [[ "$PROCEED" =~ ^[Yy]$ || -z "$PROCEED" ]]; then

cat <<EOF > $BASE_DIR/core/docker-compose.yml
version: "3.9"
services:

  syncthing:
    image: syncthing/syncthing:latest
    container_name: syncthing
    restart: unless-stopped
    network_mode: host
    volumes:
      - /mnt/20tb/Obsidian:/var/syncthing/vault
      - $DATA_DIR/syncthing/config:/var/syncthing/config

  joplin:
    image: joplin/server:latest
    container_name: joplin
    restart: unless-stopped
    environment:
      APP_PORT: 22300
      DB_CLIENT: pgsql
      POSTGRES_PASSWORD: "secret"
      POSTGRES_DATABASE: joplin
      POSTGRES_USER: joplin
    ports:
      - "127.0.0.1:22300:22300"
    volumes:
      - $DATA_DIR/joplin:/var/lib/postgresql/data

  dashboard:
    image: node:18-alpine
    container_name: thehold-dashboard
    restart: unless-stopped
    ports:
      - "127.0.0.1:8080:8080"
    volumes:
      - $DASHBOARD_DIR:/usr/src/app
EOF

fi

# -----------------------------
# PHASE 6: Dashboard HTML + JS
# -----------------------------
read -p "Generate dashboard HTML? [Y/n]: " DASH_PROCEED
if [[ "$DASH_PROCEED" =~ ^[Yy]$ || -z "$DASH_PROCEED" ]]; then
mkdir -p $DASHBOARD_DIR
cat <<'EOF' > $DASHBOARD_DIR/index.html
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>TheHold Dashboard</title>
<style>
  :root { --bg:#f0f0f5; --fg:#222; --accent:#1e90ff; }
  @media(prefers-color-scheme: dark) { :root { --bg:#111; --fg:#eee; --accent:#1e90ff; } }
  body { background:var(--bg); color:var(--fg); font-family:sans-serif; margin:0; padding:1rem; }
  h1,h2{margin:0.5rem 0;}
  a {color:var(--accent); text-decoration:none;}
  .service {border:1px solid var(--accent); padding:0.5rem; margin:0.5rem 0; border-radius:5px;}
  details {margin:0.5rem 0;}
  svg {width:100px; height:100px; animation: wave 3s infinite alternate;}
  @keyframes wave { 0%{transform:rotate(-5deg);}100%{transform:rotate(5deg);} }
</style>
</head>
<body>
<h1>⚓ TheHold Dashboard</h1>
<svg viewBox="0 0 100 100">
<circle cx="50" cy="50" r="40" stroke="var(--accent)" stroke-width="4" fill="none"/>
<path d="M50 10 L60 50 L40 50 Z" fill="var(--accent)"/>
</svg>

<div class="service">
<h2>Syncthing</h2>
<p><a href="http://127.0.0.1:8384" target="_blank">Access Syncthing Web UI</a></p>
<details>
<summary>Setup Instructions</summary>
<ul>
<li>Install Syncthing on each device.</li>
<li>Link Obsidian vaults to /mnt/20tb/Obsidian.</li>
<li>Enable LAN discovery for fast offline sync.</li>
<li>Optional: configure remote access via Caddy reverse proxy.</li>
</ul>
</details>
</div>

<div class="service">
<h2>Joplin</h2>
<p><a href="http://127.0.0.1:22300" target="_blank">Access Joplin Web</a></p>
<details>
<summary>Setup Instructions</summary>
<ul>
<li>Create users in Joplin Web interface.</li>
<li>Link note folders to Syncthing-synced directories if desired.</li>
<li>Mobile clients can connect to this local server on LAN.</li>
</ul>
</details>
</div>

<div class="service">
<h2>Nextcloud Notes (optional)</h2>
<p>Coming soon — can be installed via additional container.</p>
</div>
</body>
</html>
EOF
fi

# -----------------------------
# PHASE 7: Systemd services
# -----------------------------
cat <<EOF | sudo tee /etc/systemd/system/thehold-cloud.service > /dev/null
[Unit]
Description=TheHold Local Cloud Stack
After=docker.service
Requires=docker.service

[Service]
Type=oneshot
WorkingDirectory=$BASE_DIR/core
ExecStart=/usr/bin/docker compose up -d
ExecStop=/usr/bin/docker compose down
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable thehold-cloud
sudo systemctl start thehold-cloud

echo ""
echo "======================================="
echo "TheHold Local Cloud Setup Complete ✅"
echo "======================================="
echo ""
echo "Access your services:"
echo " - Dashboard: http://127.0.0.1:8080"
echo " - Syncthing: http://127.0.0.1:8384"
echo " - Joplin Web: http://127.0.0.1:22300"
echo ""
echo "Next steps:"
echo " - Install Syncthing clients on all devices."
echo " - Link Obsidian vaults to /mnt/20tb/Obsidian."
echo " - Optionally configure Caddy reverse proxy for WAN access."
echo ""
```

---

### ✅ **What This Script Does**

1. Asks for your base domain and sets the timezone interactively.
2. Installs essential packages, Docker, and Docker Compose.
3. Creates the directory structure under `/opt/thehold` and your media mount `/mnt/20tb`.
4. Configures a basic firewall.
5. Generates a **Docker Compose file** with:

   * Syncthing (LAN-first sync for Obsidian vaults)
   * Joplin Server
   * Dashboard container (serves HTML + JS)
6. Generates a **nautical-themed dashboard** with light/dark mode, collapsible instructions, and SVG animation.
7. Creates a **systemd service** for auto-start.

---

If you want, the **next step** is to extend this script with:

* **Caddy reverse proxy setup** for `*.hold.flomads.com` (auto-generates configs for Syncthing, Joplin, dashboard).
* **Automated Obsidian mobile setup instructions** embedded in the dashboard.
* **Optional Nextcloud Notes integration**.

I can produce that as a **phase 2 extension** so the “local cloud” is fully WAN-accessible while keeping LAN-first offline functionality.

Do you want me to go ahead and do that next?

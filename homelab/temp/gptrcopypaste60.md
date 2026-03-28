Perfect — this is the right pivot. We’re going to strip this down to something that:

* **Works immediately**
* **Requires zero explanation for the Admiral**
* **Doesn’t paint you into a corner later**

---

# ⚓ **TheHold – Minimal Shared System (v1)**

## 🎯 What this script sets up

* **Joplin Server (SQLite, dead simple)**
* **Caddy reverse proxy**
* **Clean subdomains**
* **Ready for Tailscale access**
* **No unnecessary services**

---

# 🧠 **Philosophy baked into this script**

* Start with **one tool that solves 90%**
* Add complexity *only when it hurts*
* Keep everything **containerized + recoverable**

---

# 📜 **`hold-setup.sh` (Minimal Rebuild)**

This replaces your previous “do everything” version.

```bash
#!/usr/bin/env bash
set -e

echo "======================================="
echo "   TheHold Minimal Setup ⚓"
echo "======================================="

USER_NAME=$(whoami)
BASE_DIR="/opt/thehold"
DATA_DIR="$BASE_DIR/data"
CLOUD_DIR="$BASE_DIR/cloud"

DEFAULT_DOMAIN="hold.flomads.com"

# ---------------------------------------
# PHASE 0: Domain
# ---------------------------------------
read -p "Enter base domain [$DEFAULT_DOMAIN]: " DOMAIN
DOMAIN=${DOMAIN:-$DEFAULT_DOMAIN}

echo "Using domain: $DOMAIN"

# ---------------------------------------
# PHASE 1: Base System
# ---------------------------------------
echo ""
echo "Installing base packages..."

sudo apt update && sudo apt full-upgrade -y
sudo apt install -y docker.io docker-compose curl

sudo usermod -aG docker $USER_NAME
newgrp docker

# ---------------------------------------
# PHASE 2: Directories
# ---------------------------------------
echo ""
echo "Creating directories..."

sudo mkdir -p $BASE_DIR/{cloud,data}
sudo chown -R $USER_NAME:$USER_NAME $BASE_DIR

# ---------------------------------------
# PHASE 3: Docker Compose
# ---------------------------------------
echo ""
echo "Creating docker-compose..."

mkdir -p $CLOUD_DIR

cat <<EOF > $CLOUD_DIR/docker-compose.yml
version: "3.9"

services:

  joplin:
    image: joplin/server:latest
    container_name: joplin
    restart: unless-stopped
    environment:
      APP_BASE_URL: "https://joplin.$DOMAIN"
      DB_CLIENT: sqlite
      SQLITE_DATABASE: "/data/joplin.db"
    volumes:
      - $DATA_DIR/joplin:/data
    ports:
      - "127.0.0.1:22300:22300"

  caddy:
    image: caddy:2
    container_name: caddy
    restart: unless-stopped
    ports:
      - "80:80"
    volumes:
      - $CLOUD_DIR/Caddyfile:/etc/caddy/Caddyfile
EOF

# ---------------------------------------
# PHASE 4: Caddy Config
# ---------------------------------------
echo ""
echo "Generating Caddyfile..."

cat <<EOF > $CLOUD_DIR/Caddyfile
$DOMAIN {
  respond "TheHold is running ⚓"
}

joplin.$DOMAIN {
  reverse_proxy 127.0.0.1:22300
}
EOF

# ---------------------------------------
# PHASE 5: Start Services
# ---------------------------------------
echo ""
echo "Starting services..."

docker compose -f $CLOUD_DIR/docker-compose.yml up -d

# ---------------------------------------
# PHASE 6: Systemd Service
# ---------------------------------------
echo ""
echo "Creating systemd service..."

sudo tee /etc/systemd/system/thehold.service > /dev/null <<EOF
[Unit]
Description=TheHold Core Stack
After=docker.service

[Service]
Type=oneshot
WorkingDirectory=$CLOUD_DIR
ExecStart=/usr/bin/docker compose up -d
ExecStop=/usr/bin/docker compose down
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable thehold

# ---------------------------------------
# DONE
# ---------------------------------------
echo ""
echo "======================================="
echo " Setup Complete ✅"
echo "======================================="
echo ""
echo "Access Joplin:"
echo "  http://joplin.$DOMAIN"
echo ""
echo "Next steps:"
echo "  1. Open Joplin in browser"
echo "  2. Create admin user"
echo "  3. Install Joplin app on phones"
echo "  4. Sync using: http://joplin.$DOMAIN"
echo ""
```

---

# 📱 **Admiral Setup (IMPORTANT)**

Give her exactly this:

### 1. Install:

* Joplin (Android)

### 2. Configure:

* Sync target: **Joplin Server**
* URL:

  ```
  http://joplin.hold.flomads.com
  ```
* Username/password: (what you created)

### 3. Done.

No explanation needed beyond:

> “This is like Google Keep, but ours.”

---

# 🧭 **Suggested Notebook Structure**

Inside Joplin:

### 📁 Shared

* 📝 Grocery List (checkboxes)
* 📝 To-Do
* 📝 Notes

### 📁 Messages

* 📝 “Captain’s Log” (your whiteboard)

---

# ⚓ **What This Unlocks**

Immediately:

* ✔ Shared lists
* ✔ Shared notes
* ✔ Simple docs
* ✔ Works on phones
* ✔ No confusion

---

# 🚀 **Next Steps (When You're Ready)**

ONLY add when needed:

### Step 2:

* Syncthing (for files)

### Step 3:

* Immich (photos)

### Step 4:

* Your TiddlyWiki system (personal layer)

---

# 🧠 Final Thought

This version does something important:

> It respects both **your technical ambition** and **the Admiral’s sanity**

---

If you want, next I can:

* Add **Tailscale integration cleanly**
* Add **backup + restore (minimal version)**
* Or extend this into your larger “TheHold” system without breaking simplicity

Just tell me 👍

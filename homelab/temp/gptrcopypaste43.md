Perfect! Let’s set up **Syncthing for TheHold** so it integrates neatly with your dashboard. This will be a **Docker-based setup** that auto-discovers folders on your 20TB drive, starts a container for Syncthing, and adds links dynamically to your dashboard.

---

## **1️⃣ Syncthing Docker Compose Generator Script**

```bash
#!/usr/bin/env bash
# File: /opt/thehold/core/setup-syncthing.sh
# Purpose: Set up Syncthing for TheHold with auto folder detection

set -euo pipefail

# Base directories
SYNCTHING_BASE=/opt/thehold/data/syncthing
MEDIA_BASE=/mnt/20tb

# Ask for device name
read -p "Enter device name for this Syncthing instance [thehold-pi]: " DEVICE_NAME
DEVICE_NAME=${DEVICE_NAME:-thehold-pi}

DEVICE_DIR="$SYNCTHING_BASE/$DEVICE_NAME"
mkdir -p "$DEVICE_DIR"

# Docker Compose path
COMPOSE_FILE="/opt/thehold/core/syncthing-$DEVICE_NAME.yml"

# Detect folders to sync (prompt user)
echo "Scanning for top-level directories to offer for sync..."
SYNC_FOLDERS=()
for DIR in "$MEDIA_BASE"/*; do
    [ -d "$DIR" ] || continue
    BASENAME=$(basename "$DIR")
    read -p "Sync folder '$BASENAME'? [y/N]: " RESP
    if [[ "$RESP" =~ ^[Yy]$ ]]; then
        SYNC_FOLDERS+=("$DIR")
    fi
done

# Generate Docker Compose
cat <<EOF > "$COMPOSE_FILE"
version: '3.8'

services:
  syncthing:
    image: syncthing/syncthing:latest
    container_name: syncthing-$DEVICE_NAME
    restart: unless-stopped
    ports:
      - '127.0.0.1:8384:8384'  # GUI
      - '22000:22000/tcp'      # sync protocol
      - '22000:22000/udp'
    volumes:
      - $DEVICE_DIR/config:/var/syncthing/config
EOF

# Mount selected folders
for FOLDER in "${SYNC_FOLDERS[@]}"; do
    FNAME=$(basename "$FOLDER")
    echo "      - $FOLDER:/var/syncthing/data/$FNAME" >> "$COMPOSE_FILE"
done

echo "✅ Docker Compose for Syncthing generated at $COMPOSE_FILE"

# Optionally start container
read -p "Start Syncthing now? [Y/n]: " START_RESP
START_RESP=${START_RESP:-Y}
if [[ "$START_RESP" =~ ^[Yy]$ ]]; then
    docker compose -f "$COMPOSE_FILE" up -d
    echo "Syncthing started. GUI available at http://127.0.0.1:8384"
fi
```

---

## **2️⃣ How It Works**

1. Prompts you for a **device name** (default `thehold-pi`).
2. Scans `/mnt/20tb` for top-level directories to **optionally sync**.
3. Generates a **Docker Compose file** for Syncthing with proper volume mounts.
4. Optionally starts the container immediately.

All synced folders are isolated per device, keeping configs clean.

---

## **3️⃣ Adding Syncthing to Dashboard**

Extend your `generate-dashboard.sh` to automatically detect any running Syncthing containers:

```bash
# Syncthing Section
cat <<EOF >> "$DASHBOARD_HTML"
<div class="section">
  <h2>Syncthing Instances</h2>
EOF

docker ps --format '{{.Names}}' | grep syncthing- | while read -r CONTAINER; do
    echo "  <div class=\"card\"><a href=\"http://127.0.0.1:8384\" target=\"_blank\">$CONTAINER GUI</a></div>" >> "$DASHBOARD_HTML"
done

echo "</div>" >> "$DASHBOARD_HTML"
```

This dynamically adds all running Syncthing instances to the dashboard.

---

## **4️⃣ Usage Notes**

* Access GUI at `http://127.0.0.1:8384` by default.
* To sync across devices, use **device IDs** inside the Syncthing GUI.
* Each folder sync is isolated under `/var/syncthing/data/<folder>`.
* After new folders are added to your 20TB, rerun `setup-syncthing.sh` to mount them.
* Run `generate-dashboard.sh` again to add Syncthing links to the dashboard.

---

I can **update your full TheHold dashboard script** next to include:

* **All core/media/TW/Syncthing sections**
* **Automatic refresh of links when containers come online**
* **Single-page, interactive, nautical-themed layout**

Do you want me to produce that unified **master dashboard script** next?

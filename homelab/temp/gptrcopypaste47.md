Perfect — let’s build a **Syncthing setup script** that integrates with Obsidian and your dashboard. This will handle containerized Syncthing, persistent folders, LAN-first configuration, and basic auto-start via systemd.

---

### `setup-syncthing.sh`

```bash
#!/usr/bin/env bash
set -e

echo "======================================="
echo "  TheHold Syncthing + Obsidian Setup 🚢"
echo "======================================="

# -----------------------------
# 1. User Variables
# -----------------------------
SYNCTHING_DIR="/opt/thehold/syncthing"
VAULT_DIR="/mnt/20tb/Obsidian"
USER_NAME=$(whoami)
WEB_PORT=8384
DEVICE_NAME="thehold-server"

mkdir -p "$SYNCTHING_DIR"
mkdir -p "$VAULT_DIR"
chown -R $USER_NAME:$USER_NAME "$SYNCTHING_DIR" "$VAULT_DIR"

# -----------------------------
# 2. Docker Compose
# -----------------------------
echo "Creating Syncthing docker-compose..."

cat <<EOF > "$SYNCTHING_DIR/docker-compose.yml"
version: "3"
services:
  syncthing:
    image: syncthing/syncthing:latest
    container_name: syncthing
    restart: unless-stopped
    network_mode: "host"
    volumes:
      - $VAULT_DIR:/var/syncthing/vault
      - $SYNCTHING_DIR/config:/var/syncthing/config
    environment:
      - PUID=1000
      - PGID=1000
      - TZ=$(timedatectl show --property=Timezone --value)
EOF

echo "✅ Docker Compose created at $SYNCTHING_DIR/docker-compose.yml"

# -----------------------------
# 3. Systemd Service
# -----------------------------
echo "Creating systemd service..."

sudo tee /etc/systemd/system/thehold-syncthing.service > /dev/null <<EOF
[Unit]
Description=TheHold Syncthing Service
After=docker.service
Requires=docker.service

[Service]
Type=oneshot
WorkingDirectory=$SYNCTHING_DIR
ExecStart=/usr/bin/docker compose up -d
ExecStop=/usr/bin/docker compose down
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable thehold-syncthing

# -----------------------------
# 4. Initial Launch
# -----------------------------
echo "Starting Syncthing container..."
sudo systemctl start thehold-syncthing

# -----------------------------
# 5. Instructions
# -----------------------------
cat <<EOF

🎉 Syncthing setup is complete!

Access the Syncthing GUI at:
  http://$(hostname -I | awk '{print $1}'):$WEB_PORT

Next steps for offline-first LAN sync with Obsidian:

1. Install Syncthing on all devices you want to sync Obsidian vaults with.
2. On this server, add the vault folder:
     $VAULT_DIR
3. Enable "Local Discovery" on all devices for LAN-only syncing.
4. On other devices, scan the folder/device ID QR code from this Syncthing instance.
5. Changes will sync automatically when devices are online on the LAN.
6. Optional: Configure "Ignore Patterns" to exclude temp/backup files.

You can manage the Syncthing container via systemd:
  sudo systemctl [start|stop|status] thehold-syncthing

EOF
```

---

### ✅ **What this script does**

1. Creates persistent folders for Syncthing config and Obsidian vault.
2. Sets up a **containerized Syncthing** using host networking (LAN discovery works automatically).
3. Creates a **systemd service** for auto-start and easy control.
4. Provides instructions for linking other devices and setting up **offline-first LAN sync**.
5. Compatible with your **dashboard**, since the container name is `syncthing` and uses port `8384`.

---

If you want, I can also generate a **ready-to-use dashboard update script** that dynamically adds Syncthing folders and new Obsidian vaults automatically — so the dashboard always reflects your latest synced vaults without manual edits.

Do you want me to do that next?

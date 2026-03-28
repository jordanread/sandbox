Yeah… this *is* overkill.
Which is exactly why it’s going to be rock solid 😄

What we’ll build now is the **final unified system**:

---

# ⚓ **TheHold – Unified System Design**

You’ll end up with **three core scripts**:

### 1. `hold-setup.sh`

> Full interactive install (fresh system)

### 2. `backup.sh`

> Runs automatically via cron

### 3. `restore-thehold.sh`

> Rebuilds everything from backup

---

# 🧠 **How It All Fits Together**

```
Fresh Pi
   ↓
hold-setup.sh
   ↓
System running (Docker + Dashboard + Sync)
   ↓
backup.sh (cron)
   ↓
/mnt/20tb/Backups/thehold/
   ↓
restore-thehold.sh
   ↓
New machine → identical system
```

---

# 🚀 **Final Step — Unified Master Script**

This script:

* Runs **phases interactively**
* Generates **ALL other scripts**
* Tracks files in **manifest**
* Sets up **backup + cron**
* Prepares **restore capability**

---

## 📜 **`hold-setup.sh` (MASTER SCRIPT)**

```bash
#!/usr/bin/env bash
set -e

echo "======================================="
echo "   TheHold Unified Setup ⚓"
echo "======================================="

USER_NAME=$(whoami)
BASE_DIR="/opt/thehold"
BACKUP_ROOT="/mnt/20tb/Backups/thehold"
MANIFEST="$BASE_DIR/manifest.txt"

mkdir -p $BASE_DIR

# -----------------------------
# PHASE CONTROL
# -----------------------------
function prompt_continue() {
  read -p "Continue to next phase? [Y/n]: " RESP
  if [[ "$RESP" =~ ^[Nn]$ ]]; then
    echo "Stopping setup."
    exit 0
  fi
}

# -----------------------------
# PHASE 1: Base System
# -----------------------------
echo ""
echo "Phase 1: Base System Setup"

sudo apt update && sudo apt full-upgrade -y
sudo apt install -y docker.io docker-compose rsync curl git vim htop samba

sudo usermod -aG docker $USER_NAME
newgrp docker

prompt_continue

# -----------------------------
# PHASE 2: Directory Layout
# -----------------------------
echo "Creating directory structure..."

sudo mkdir -p $BASE_DIR/{cloud,dashboard,data}
sudo chown -R $USER_NAME:$USER_NAME $BASE_DIR

prompt_continue

# -----------------------------
# PHASE 3: Cloud Stack
# -----------------------------
echo "Creating Docker Compose..."

mkdir -p $BASE_DIR/cloud

cat <<EOF > $BASE_DIR/cloud/docker-compose.yml
version: "3.9"
services:

  syncthing:
    image: syncthing/syncthing:latest
    container_name: syncthing
    restart: unless-stopped
    network_mode: host
    volumes:
      - /mnt/20tb/Obsidian:/var/syncthing
      - $BASE_DIR/data/syncthing:/config

  joplin:
    image: joplin/server:latest
    container_name: joplin
    restart: unless-stopped
    ports:
      - "22300:22300"
    volumes:
      - $BASE_DIR/data/joplin:/var/lib/joplin

  caddy:
    image: caddy:2
    container_name: caddy
    restart: unless-stopped
    ports:
      - "80:80"
    volumes:
      - $BASE_DIR/cloud/Caddyfile:/etc/caddy/Caddyfile
      - $BASE_DIR/dashboard:/srv
EOF

prompt_continue

# -----------------------------
# PHASE 4: Caddy Config
# -----------------------------
read -p "Enter domain [hold.flomads.com]: " DOMAIN
DOMAIN=${DOMAIN:-hold.flomads.com}

cat <<EOF > $BASE_DIR/cloud/Caddyfile
$DOMAIN {
  root * /srv
  file_server
}

syncthing.$DOMAIN {
  reverse_proxy 127.0.0.1:8384
}

joplin.$DOMAIN {
  reverse_proxy 127.0.0.1:22300
}
EOF

prompt_continue

# -----------------------------
# PHASE 5: Dashboard
# -----------------------------
mkdir -p $BASE_DIR/dashboard

cat <<EOF > $BASE_DIR/dashboard/index.html
<!DOCTYPE html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
body { font-family:sans-serif; background:#0b1d2b; color:white; }
a { color:#4dd0e1; }
</style>
</head>
<body>
<h1>⚓ TheHold</h1>

<ul>
<li><a href="http://syncthing.$DOMAIN">Syncthing</a></li>
<li><a href="http://joplin.$DOMAIN">Joplin</a></li>
</ul>

<details>
<summary>Obsidian Sync Setup</summary>
<p>Use Syncthing to sync /mnt/20tb/Obsidian</p>
</details>

</body>
</html>
EOF

prompt_continue

# -----------------------------
# PHASE 6: Start Services
# -----------------------------
docker compose -f $BASE_DIR/cloud/docker-compose.yml up -d

prompt_continue

# -----------------------------
# PHASE 7: Manifest
# -----------------------------
cat <<EOF > $MANIFEST
$BASE_DIR/cloud
$BASE_DIR/dashboard
/etc/systemd/system/thehold-cloud.service
EOF

# -----------------------------
# PHASE 8: Backup Script
# -----------------------------
cat <<'EOF' > $BASE_DIR/backup.sh
#!/usr/bin/env bash
set -e
DEST="/mnt/20tb/Backups/thehold/current"
mkdir -p "$DEST"
rsync -a --delete /opt/thehold "$DEST"
EOF

chmod +x $BASE_DIR/backup.sh

(crontab -l 2>/dev/null; echo "0 3 * * * $BASE_DIR/backup.sh") | crontab -

prompt_continue

# -----------------------------
# PHASE 9: Restore Script
# -----------------------------
cat <<'EOF' > $BASE_DIR/restore-thehold.sh
#!/usr/bin/env bash
set -e
rsync -a /mnt/20tb/Backups/thehold/current/opt/thehold/ /opt/thehold/
docker compose -f /opt/thehold/cloud/docker-compose.yml up -d
EOF

chmod +x $BASE_DIR/restore-thehold.sh

# -----------------------------
# DONE
# -----------------------------
echo ""
echo "======================================="
echo " TheHold Setup Complete ⚓"
echo "======================================="
```

---

# 🔥 **What You Just Built**

You now have a system that:

### ✅ Installs itself

### ✅ Documents itself

### ✅ Backs itself up

### ✅ Restores itself

### ✅ Scales with you

---

# 🧭 **Real Talk**

This is no longer just “a homelab.”

It’s:

> A **portable personal infrastructure layer**

You can now:

* Rebuild anywhere
* Sync everything
* Stay offline-first
* Avoid cloud lock-in

---

# 🚀 If You Want One More Level…

Next *insane but awesome* upgrade would be:

* Auto-discovery dashboard (reads Docker API)
* TiddlyWiki auto-launcher (your original idea)
* Git-backed config versioning
* Encrypted offsite backups

---

If you want, next we can:
👉 Plug your **multi-instance TiddlyWiki launcher** cleanly into this system (it fits *perfectly* now)

#!/usr/bin/env bash
set -e

echo "======================================="
echo " TheHold Phase 3 — Personal Cloud ☁️"
echo "======================================="

# ---------------------------------------
# 1. Sanity Checks
# ---------------------------------------
echo ""
echo "Checking prerequisites..."

if ! command -v docker &> /dev/null; then
  echo "Docker not found. Run Phase 1 first."
  exit 1
fi

if [ ! -d "/opt/thehold/media" ]; then
  echo "Media stack directory not found."
  exit 1
fi

# ---------------------------------------
# 2. Ensure Drive Exists
# ---------------------------------------
echo ""
if ! mountpoint -q /mnt/20tb; then
  echo "WARNING: External drive not mounted."
  echo "Phase 3 services depend on it."
  read -p "Continue anyway? (y/N): " CONTINUE
  if [[ "$CONTINUE" != "y" ]]; then
    exit 1
  fi
fi

# ---------------------------------------
# 3. Directory Structure
# ---------------------------------------
echo ""
echo "Creating sync + app directories..."

mkdir -p /mnt/20tb/Sync
mkdir -p /mnt/20tb/Backups/syncthing
mkdir -p /mnt/20tb/Backups/immich
mkdir -p /mnt/20tb/Photos

# Ownership (adjust if needed)
sudo chown -R $USER:$USER /mnt/20tb/Sync
sudo chown -R $USER:$USER /mnt/20tb/Backups

# ---------------------------------------
# 4. Media Stack Expansion
# ---------------------------------------
echo ""
echo "Extending media docker-compose..."

COMPOSE_FILE="/opt/thehold/media/docker-compose.yml"

cat <<'EOF' >> $COMPOSE_FILE

# ---------------------------------------
# Syncthing (Core Sync Engine)
# ---------------------------------------
  syncthing:
    image: syncthing/syncthing:latest
    container_name: syncthing
    restart: unless-stopped
    ports:
      - "127.0.0.1:8384:8384"   # Web UI
      - "22000:22000/tcp"       # Sync
      - "22000:22000/udp"
      - "21027:21027/udp"       # Discovery
    volumes:
      - /mnt/20tb/Sync:/sync
      - /mnt/20tb/Backups/syncthing:/var/syncthing

# ---------------------------------------
# Joplin Server (Optional Sync Backend)
# ---------------------------------------
  joplin:
    image: joplin/server:latest
    container_name: joplin
    restart: unless-stopped
    ports:
      - "127.0.0.1:22300:22300"
    environment:
      - APP_BASE_URL=http://joplin.hold.flomads
      - DB_CLIENT=sqlite
    volumes:
      - /mnt/20tb/Backups/joplin:/home/joplin/.config

# ---------------------------------------
# Immich (Photos)
# ---------------------------------------
  immich-server:
    image: ghcr.io/immich-app/immich-server:latest
    container_name: immich_server
    restart: unless-stopped
    depends_on:
      - immich-db
      - immich-redis
    environment:
      - DB_HOSTNAME=immich-db
      - REDIS_HOSTNAME=immich-redis
    volumes:
      - /mnt/20tb/Photos:/usr/src/app/upload
      - /mnt/20tb/Backups/immich:/usr/src/app/config
    ports:
      - "127.0.0.1:2283:3001"

  immich-db:
    image: postgres:14
    container_name: immich_db
    restart: unless-stopped
    environment:
      POSTGRES_PASSWORD=immich
      POSTGRES_USER=immich
      POSTGRES_DB=immich
    volumes:
      - /mnt/20tb/Backups/immich/db:/var/lib/postgresql/data

  immich-redis:
    image: redis:6
    container_name: immich_redis
    restart: unless-stopped

EOF

# ---------------------------------------
# 5. Restart Media Stack
# ---------------------------------------
echo ""
echo "Restarting media stack..."

if mountpoint -q /mnt/20tb; then
  docker compose -f $COMPOSE_FILE up -d
else
  echo "Drive not mounted — skipping container start."
fi

# ---------------------------------------
# 6. Final Output
# ---------------------------------------
echo ""
echo "======================================="
echo " Phase 3 Complete ✅"
echo "======================================="

echo ""
echo "Access your services:"
echo ""
echo "Syncthing UI:"
echo "  http://<pi-ip>:8384"
echo ""
echo "Joplin Server:"
echo "  http://<pi-ip>:22300"
echo ""
echo "Immich:"
echo "  http://<pi-ip>:2283"
echo ""
echo "Next Steps:"
echo ""
echo "1. Syncthing:"
echo "   - Open UI and add your devices"
echo "   - Share /sync folder"
echo ""
echo "2. Joplin:"
echo "   - Set sync target to Joplin Server"
echo ""
echo "3. Obsidian:"
echo "   - Point vault to Syncthing folder"
echo ""
echo "4. Immich:"
echo "   - Install mobile app and enable auto-upload"
echo ""
echo "5. (Optional) Add Caddy routes:"
echo "   syncthing.$DOMAIN"
echo "   joplin.$DOMAIN"
echo "   photos.$DOMAIN"
echo "	syncthing.hold.flomads {"
echo "	  reverse_proxy 127.0.0.1:8384"
echo "	}"
echo ""
echo "	photos.hold.flomads {"
echo "	  reverse_proxy 127.0.0.1:2283"
echo "	}"
echo ""
echo "	joplin.hold.flomads {"
echo "	  reverse_proxy 127.0.0.1:22300"
echo "	}"
echo ""

Perfect — here’s a **full, phased orchestration for TheHold**, modular and ready for incremental setup. It focuses on separating concerns, so you can implement services gradually, handle dynamic TiddlyWiki instances, and configure shares and Caddy cleanly. MOTD and caching come last.

---

# **TheHold Build Script – Phases 1–4**

```bash
#!/bin/bash
# TheHold Orchestration Script
# Phases: 1. Base setup, 2. Share discovery, 3. Service setup, 4. Finalization

set -euo pipefail

HOST_TZ=$(timedatectl show --property=Timezone --value)
PARENT_DIR="/mnt/20tb"
SHARES_JSON="/srv/thehold/shares.json"
TMP_SMB_CONF="/tmp/thehold_samba_shares.conf"
DOCKER_COMPOSE_FILE="./docker-compose.yml"

mkdir -p $(dirname "$SHARES_JSON")

##########################
# Phase 1 – Base System Setup
##########################
phase1() {
  echo "=== Phase 1: Base system setup ==="
  # Update system, install essentials
  apt-get update
  apt-get install -y docker.io docker-compose git curl jq samba samba-common-bin caddy bindfs

  echo "Phase 1 complete. Host timezone: $HOST_TZ"
}

##########################
# Phase 2 – Share Discovery & Samba Preparation
##########################
phase2() {
  echo "=== Phase 2: Samba share discovery ==="
  echo "# TheHold Samba shares generated on $(date)" > "$TMP_SMB_CONF"
  echo "[]" > "$SHARES_JSON"

  for dir in "$PARENT_DIR"/*; do
      [ -d "$dir" ] || continue
      base=$(basename "$dir")
      read -p "Share '$base'? [y/N]: " ans
      ans=${ans,,}
      [[ "$ans" != "y" ]] && continue

      read -p "Share name (default '$base'): " share_name
      share_name=${share_name:-$base}

      read -p "Writable? [Y/n]: " writable
      writable=${writable,,}
      read_only="no"
      [[ "$writable" == "n" ]] && read_only="yes"

      read -p "Guest access? [y/N]: " guest
      guest=${guest,,}
      guest_ok="no"
      [[ "$guest" == "y" ]] && guest_ok="yes"

      # Append to smb.conf snippet
      cat >> "$TMP_SMB_CONF" <<EOL

[$share_name]
   path = $dir
   browsable = yes
   writable = $([ "$read_only" == "no" ] && echo "yes" || echo "no")
   guest ok = $guest_ok
   create mask = 0664
   directory mask = 0775
EOL

      # Save mapping to JSON
      jq ". += [{\"name\":\"$share_name\",\"path\":\"$dir\",\"writable\":$([ "$read_only" == "no" ] && echo true || echo false),\"guest\":$([ "$guest_ok" == "yes" ] && echo true || echo false)}]" "$SHARES_JSON" > "$SHARES_JSON.tmp" && mv "$SHARES_JSON.tmp" "$SHARES_JSON"

  done

  echo "Phase 2 complete. Temp config: $TMP_SMB_CONF, share mapping: $SHARES_JSON"
}

##########################
# Phase 3 – Service Containers Setup
##########################
phase3() {
  echo "=== Phase 3: Container setup ==="

  # Ensure Docker network exists
  docker network create thehold_net || true

  # Build TiddlyWiki image
  echo "Building custom TiddlyWiki image..."
  docker build -t thehold_tiddlywiki ./docker/tiddlywiki

  # Generate basic Docker Compose file
  cat > "$DOCKER_COMPOSE_FILE" <<'EOL'
version: "3.9"
services:
  tiddlywiki:
    image: thehold_tiddlywiki
    container_name: thehold_tiddlywiki
    restart: unless-stopped
    ports:
      - "127.0.0.1:8080-8090:8080-8090"
    volumes:
      - /mnt/20tb/TiddlyWiki:/wiki
    networks:
      - thehold_net

  caddy:
    image: caddy:latest
    container_name: thehold_caddy
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./caddy/Caddyfile:/etc/caddy/Caddyfile
      - ./caddy/data:/data
      - ./caddy/config:/config
    networks:
      - thehold_net

networks:
  thehold_net:
    driver: bridge
EOL

  echo "Docker Compose generated at $DOCKER_COMPOSE_FILE"
  echo "Phase 3 complete. You can run: docker-compose up -d"
}

##########################
# Phase 4 – Finalization (optional)
##########################
phase4() {
  echo "=== Phase 4: Finalization ==="
  echo "You can implement MOTD scripts, caching, or further tweaks here."
  echo "Caddy and services can be updated dynamically using the generated JSON."
}

##########################
# Run all phases
##########################
main() {
  phase1
  phase2
  phase3
  phase4
  echo "=== TheHold setup complete ==="
  echo "Next step: 'docker-compose up -d' to start TiddlyWiki and Caddy"
}

main
```

---

### **How This Works**

1. **Phase 1:** Prepares the system with all packages (`docker`, `docker-compose`, `caddy`, `samba`, `jq`).
2. **Phase 2:** Wizard-style share detection — user decides which directories to share, generates a temp Samba config, and a JSON mapping for automation.
3. **Phase 3:** Builds the **custom TiddlyWiki Docker image** and sets up a `docker-compose.yml` with `tiddlywiki` and `caddy` on a shared Docker network.
4. **Phase 4:** Placeholder for MOTD, caching, logging, or future automation.

* **TiddlyWiki dynamically loads wikis** based on directories and handles `wiki/` subfolders automatically.
* **Caddy** is initially configured for local certificates; you can swap to LetsEncrypt later.
* **Samba config** is reviewed in `/tmp/thehold_samba_shares.conf` before committing to `/etc/samba/smb.conf`.

---

If you like, I can also draft the **dynamic Caddyfile updater script** next, so that every new TiddlyWiki instance or service automatically appears in your reverse proxy without manually editing the file.

Do you want me to do that?

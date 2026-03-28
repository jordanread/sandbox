Perfect — here’s how we can fold the **TiddlyWiki custom image and multi-instance setup** directly into your Phase 2 bootstrap script for TheHold. This will handle:

* Building the TiddlyWiki image once.
* Scanning `/mnt/20tb/TiddlyWiki` for all wikis (root or `wiki/` subdir).
* Launching each wiki in its own container with automatic port assignment.
* Generating a `run-tw.sh` script for dynamic container startup.

---

### **1. TiddlyWiki Dockerfile (auto-created)**

```bash
cat <<'EOF' > /opt/thehold/tiddlywiki/Dockerfile
FROM node:18-alpine
RUN npm install -g tiddlywiki
WORKDIR /wiki
CMD ["tiddlywiki", "/wiki", "--listen", "host=0.0.0.0", "port=8080"]
EOF
```

---

### **2. `run-tw.sh` script for dynamic instance startup**

```bash
cat <<'EOF' > /opt/thehold/tiddlywiki/run-tw.sh
#!/usr/bin/env bash
set -e

TW_ROOT=${TW_ROOT:-/mnt/20tb/TiddlyWiki}
BASE_PORT=${BASE_PORT:-8088}

# Build the custom image if not present
if ! docker image inspect thehold/tiddlywiki:latest > /dev/null 2>&1; then
    echo "Building TiddlyWiki image..."
    docker build -t thehold/tiddlywiki:latest "$TW_ROOT"
fi

PORT=$BASE_PORT

# Iterate over all wiki directories (root or wiki/)
find "$TW_ROOT" -mindepth 1 -maxdepth 2 -type f -name "tiddlywiki.info" | while read INFO_FILE; do
    WIKI_DIR=$(dirname "$INFO_FILE")
    NAME=$(basename "$WIKI_DIR" | tr '[:upper:]' '[:lower:]')
    
    # Check if container already exists
    if docker ps -a --format '{{.Names}}' | grep -qw "tw-$NAME"; then
        echo "Container tw-$NAME already exists, skipping..."
    else
        echo "Starting wiki: $NAME on port $PORT"
        docker run -d \
            --name "tw-$NAME" \
            -v "$WIKI_DIR:/wiki" \
            -p "$PORT:8080" \
            thehold/tiddlywiki:latest
    fi
    PORT=$((PORT+1))
done
EOF

chmod +x /opt/thehold/tiddlywiki/run-tw.sh
```

---

### **3. Docker Compose service for TiddlyWiki**

Add this to your **media or core `docker-compose.yml`**, or make a separate one:

```yaml
services:
  tiddlywiki-runner:
    container_name: tiddlywiki-runner
    image: thehold/tiddlywiki:latest
    working_dir: /mnt/20tb/TiddlyWiki
    volumes:
      - /mnt/20tb/TiddlyWiki:/mnt/20tb/TiddlyWiki
    entrypoint: ["/opt/thehold/tiddlywiki/run-tw.sh"]
```

* All discovered wikis will start automatically.
* Ports increment from 8088 upwards.
* Already-running containers are skipped.

---

### **4. Optional: Base wikis for Caddy reverse proxy**

If you want static names like `commonplace` or `flomads`, you can define a mapping in `run-tw.sh`:

```bash
declare -A BASE_WIKIS=(
    [commonplace]=8088
    [flomads]=8089
    [grok]=8090
    [tw]=8091
)
```

Then, when iterating, if `NAME` matches a key in `BASE_WIKIS`, assign that port; otherwise, increment.

---

### **5. Integration**

* Step 1: Install Docker, setup drives, firewall (your Phase 1 script).
* Step 2: Create `/opt/thehold/tiddlywiki` folder, drop `Dockerfile` + `run-tw.sh`.
* Step 3: Mount `/mnt/20tb/TiddlyWiki`.
* Step 4: `docker compose -f /opt/thehold/media/docker-compose.yml up -d` or run `/opt/thehold/tiddlywiki/run-tw.sh` manually.

---

This gives you a **fully automated, offline-capable, multi-instance TiddlyWiki stack**. Each wiki gets its own container and port, and the image is cached locally so no internet is needed after the first build.

---

I can also **update your full Phase 2 bootstrap script** to include **all of this** so that a fresh Raspberry Pi OS install will do everything end-to-end automatically — drive mount, Docker, multi-instance TiddlyWiki, Caddy stub, media stack, everything.

Do you want me to do that next?

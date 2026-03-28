Perfect — we can do a fully **self-contained setup**. The plan is:

1. **Custom image** `tiddlywiki:latest` based on `node:18-alpine` with TiddlyWiki installed.
2. Mount `/mnt/20tb/Documents/TiddlyWiki` → `/wiki` (your 20TB volume).
3. `run-wikis.sh` inside the container: starts fixed base wikis + auto-discovers additional ones, generates Caddy snippet.
4. Expose a **port range** for dynamic wikis.
5. Caddy can reverse-proxy fixed and dynamic wikis.
6. Everything runs offline — no npm install at runtime.

---

### 1️⃣ Dockerfile for Custom TiddlyWiki Image

```dockerfile id="b2xh0n"
# Dockerfile
FROM node:18-alpine

# Install TiddlyWiki globally
RUN npm install -g tiddlywiki

# Create work directory
WORKDIR /wiki

# Copy startup script
COPY run-wikis.sh /wiki/run-wikis.sh
RUN chmod +x /wiki/run-wikis.sh

# Default command (can be overridden by docker-compose)
CMD ["sh", "/wiki/run-wikis.sh", "--auto"]
```

✅ This image will **already have TiddlyWiki installed**, so no WAN access is needed at runtime.

---

### 2️⃣ `run-wikis.sh` (updated with Caddy snippet)

```bash id="msll1p"
#!/bin/sh
# run-wikis.sh
# Starts fixed wikis + dynamic wikis + generates Caddy snippet
# Usage: ./run-wikis.sh [--auto]

BASE_PORT=8088
MAX_WIKIS=10
COUNT=0
CADDY_SNIPPET="/wiki/caddy_dynamic_wikis.caddy"

# Clear previous snippet
> "$CADDY_SNIPPET"

# Fixed base wikis with preassigned ports
declare -A FIXED_WIKIS
FIXED_WIKIS=( 
  ["commonplace"]=8080
  ["flomads"]=8081
  ["grok"]=8082
  ["tw-dev"]=8083
)

start_wiki() {
    WIKI_PATH=$1
    PORT=$2
    NAME=$(basename "$WIKI_PATH")
    LOG_FILE="$WIKI_PATH/tw.log"
    echo "Starting wiki '$NAME' at $WIKI_PATH on port $PORT (log: $LOG_FILE)"
    tiddlywiki "$WIKI_PATH" --listen host=0.0.0.0 port="$PORT" >>"$LOG_FILE" 2>&1 &

    # Generate Caddy snippet for dynamic wikis only
    SKIP=false
    for FIXED in "${!FIXED_WIKIS[@]}"; do
        [ "$NAME" = "$FIXED" ] && SKIP=true
    done
    [ "$SKIP" = true ] && return
    echo "$NAME.wiki.hold.com { reverse_proxy 127.0.0.1:$PORT }" >> "$CADDY_SNIPPET"
}

# 1️⃣ Start fixed wikis
for WIKI_NAME in "${!FIXED_WIKIS[@]}"; do
    [ -d "$WIKI_NAME" ] && start_wiki "$WIKI_NAME" "${FIXED_WIKIS[$WIKI_NAME]}"
done

# 2️⃣ Auto-discover additional wikis
if [ "$1" = "--auto" ]; then
    find . -type f -name "tiddlywiki.info" | while read INFO_FILE; do
        [ $COUNT -ge $MAX_WIKIS ] && break
        WIKI_DIR=$(dirname "$INFO_FILE")
        SKIP=false
        for FIXED in "${!FIXED_WIKIS[@]}"; do
            [ "$(realpath $WIKI_DIR)" = "$(realpath $FIXED)" ] && SKIP=true
        done
        [ "$SKIP" = true ] && continue

        start_wiki "$WIKI_DIR" $((BASE_PORT + COUNT))
        COUNT=$((COUNT + 1))
    done
fi

# Keep container alive
wait
```

---

### 3️⃣ Full `docker-compose.yml`

```yaml id="5q1nht"
version: "3.9"

services:
  tiddlywiki:
    build:
      context: .
      dockerfile: Dockerfile
    container_name: tiddlywiki
    restart: unless-stopped
    working_dir: /wiki
    command: sh /wiki/run-wikis.sh --auto
    ports:
      - "127.0.0.1:8080-8099:8080-8099"  # fixed + dynamic wikis
    volumes:
      - /mnt/20tb/Documents/TiddlyWiki:/wiki

  caddy:
    image: caddy:2-alpine
    container_name: caddy
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./Caddyfile:/etc/caddy/Caddyfile
      - /mnt/20tb/Documents/TiddlyWiki:/wiki  # for dynamic snippet import
      - caddy_data:/data
      - caddy_config:/config

volumes:
  caddy_data:
  caddy_config:
```

**Key Points:**

* `tiddlywiki` uses **our custom image**, so TiddlyWiki is already installed.
* Exposes a **full port range (8080–8099)** for base + dynamic wikis.
* `caddy` imports `/wiki/caddy_dynamic_wikis.caddy` in the main `Caddyfile`:

```caddyfile id="yvl3ig"
# Caddyfile
wiki.hold.commonplace.com {
    reverse_proxy 127.0.0.1:8080
}

wiki.hold.flomads.com {
    reverse_proxy 127.0.0.1:8081
}

wiki.hold.grok.com {
    reverse_proxy 127.0.0.1:8082
}

wiki.hold.tw-dev.com {
    reverse_proxy 127.0.0.1:8083
}

import /wiki/caddy_dynamic_wikis.caddy
```

* Dynamic wikis get their own hostname: `wiki-name.wiki.hold.com`.
* Logs for each wiki live inside their wiki folder: `/wiki/<wiki>/tw.log`.

---

✅ With this setup:

1. Container starts **instantly** — no npm install needed at runtime.
2. Base wikis are always on fixed ports for Caddy.
3. Dynamic wikis discovered automatically, assigned ports, and get Caddy reverse-proxy entries.
4. Fully offline capable — only needs WAN if you want Caddy TLS/Let's Encrypt (optional).

---

If you want, I can also **tweak `run-wikis.sh`** to **auto-increment dynamic ports even if some base wiki ports are skipped**, so you don’t risk port conflicts if a fixed wiki is missing.

Do you want me to do that too?

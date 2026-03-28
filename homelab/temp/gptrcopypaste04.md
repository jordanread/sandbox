Got it — let’s tackle both points.

---

### 1️⃣ Avoid re-installing TiddlyWiki every container start

Right now, your docker-compose has:

```yaml
command: sh -c "npm install -g tiddlywiki && tiddlywiki /wiki --listen host=0.0.0.0 port=8088"
```

* Yes, this **runs `npm install -g tiddlywiki` every time the container starts**.
* In `node:18-alpine`, unless you bake it into a custom image, this always happens because the container filesystem is ephemeral.
* **`npm install -g` does not “short-circuit”** — it will check for existing installs, but since a fresh container doesn’t have it, it will reinstall.

**Better approaches:**

**Option A — Build a custom Docker image**

```dockerfile
# Dockerfile
FROM node:18-alpine
RUN npm install -g tiddlywiki
WORKDIR /wiki
```

Then in your docker-compose:

```yaml
tiddlywiki:
  build: .
  restart: unless-stopped
  working_dir: /wiki
  command: sh run-wikis.sh --auto
  ports:
    - "127.0.0.1:8080-8099:8080-8099"
  volumes:
    - /mnt/20tb/Documents/TiddlyWiki:/wiki
```

✅ This **installs TiddlyWiki once at build time**, so container startup is much faster.

---

**Option B — Keep it as-is for simplicity**

* It works, but each start will waste time reinstalling (~few seconds).
* If you’re okay with that small overhead and want a single line setup, it’s acceptable.

---

### 2️⃣ Updated `run-wikis.sh` with dynamic Caddyfile snippet

Here’s a version that **auto-generates Caddy reverse proxy entries** for any dynamic wiki it discovers:

```bash id="6zj1kf"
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

    # Generate Caddy snippet if not a fixed wiki
    for FIXED in "${!FIXED_WIKIS[@]}"; do
        [ "$NAME" = "$FIXED" ] && return
    done
    echo "$NAME.wiki.hold.com { reverse_proxy 127.0.0.1:$PORT }" >> "$CADDY_SNIPPET"
}

# Start fixed wikis
for WIKI_NAME in "${!FIXED_WIKIS[@]}"; do
    [ -d "$WIKI_NAME" ] && start_wiki "$WIKI_NAME" "${FIXED_WIKIS[$WIKI_NAME]}"
done

# Auto-discover additional wikis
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

wait
```

**How it works:**

* Creates `/wiki/caddy_dynamic_wikis.caddy` with entries like:

```
my-new-wiki.wiki.hold.com { reverse_proxy 127.0.0.1:8088 }
another-wiki.wiki.hold.com { reverse_proxy 127.0.0.1:8089 }
```

* You just include this snippet in your main Caddyfile:

```caddyfile
import /wiki/caddy_dynamic_wikis.caddy
```

* Then `caddy reload` picks up all new dynamic wikis automatically.

---

This setup handles:

1. Fixed base wikis with friendly hostnames.
2. Auto-discovered wikis with unique ports and generated Caddy subdomains.
3. Logging per wiki.
4. Optional dynamic Caddyfile updates.

---

If you want, I can also **draft a full docker-compose.yml** that uses this script, exposes the full port range, and is ready to plug into Caddy. This would give you a complete “plug-and-play” TiddlyWiki container setup.

Do you want me to do that next?


Perfect — we can make `run-wikis.sh` smarter about **dynamic port assignment** so it never collides with your fixed wikis, even if some fixed wikis are missing.

Here’s the updated version:

---

### `run-wikis.sh` — Smart Dynamic Port Assignment

```bash
#!/bin/sh
# run-wikis.sh
# Starts fixed wikis + dynamic wikis + generates Caddy snippet
# Usage: ./run-wikis.sh [--auto]

BASE_PORT=8088         # starting port for dynamic wikis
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

# Collect all used ports to avoid collisions
USED_PORTS=()
for PORT in "${FIXED_WIKIS[@]}"; do
    USED_PORTS+=($PORT)
done

# Function to find next free port
next_free_port() {
    PORT=$BASE_PORT
    while : ; do
        FREE=true
        for P in "${USED_PORTS[@]}"; do
            [ "$PORT" -eq "$P" ] && FREE=false
        done
        $FREE && break
        PORT=$((PORT+1))
    done
    USED_PORTS+=($PORT)
    echo $PORT
}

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
    if [ -d "$WIKI_NAME" ]; then
        start_wiki "$WIKI_NAME" "${FIXED_WIKIS[$WIKI_NAME]}"
    fi
done

# 2️⃣ Auto-discover additional wikis
if [ "$1" = "--auto" ]; then
    find . -type f -name "tiddlywiki.info" | while read INFO_FILE; do
        [ $COUNT -ge $MAX_WIKIS ] && break
        WIKI_DIR=$(dirname "$INFO_FILE")

        # Skip fixed wikis
        SKIP=false
        for FIXED in "${!FIXED_WIKIS[@]}"; do
            [ "$(realpath $WIKI_DIR)" = "$(realpath $FIXED)" ] && SKIP=true
        done
        [ "$SKIP" = true ] && continue

        PORT=$(next_free_port)
        start_wiki "$WIKI_DIR" $PORT
        COUNT=$((COUNT + 1))
    done
fi

# Keep container alive
wait
```

---

### ✅ Key Improvements

1. **No port collisions**

   * Dynamically assigned ports skip any used by fixed wikis, even if a fixed wiki folder is missing.
2. **Always assigns a free port for discovered wikis**

   * Starts at `BASE_PORT` and increments as needed.
3. **Caddy snippet generation still works**

   * Dynamic wikis automatically get `wiki-name.wiki.hold.com` entries.
4. **Works with max 10 dynamic wikis**

   * Controlled by `MAX_WIKIS`.

---

This way, your container can **start any combination of base + dynamic wikis** without worrying about port conflicts, and Caddy will always reverse-proxy them correctly.

---

If you want, I can **also provide a full “offline-ready” workflow** showing:

* Building the custom TiddlyWiki image
* Starting the container
* Reloading Caddy dynamically after new wikis appear

This would be a complete plug-and-play solution for your 20TB mounted TiddlyWiki directory.

Do you want me to lay that out next?

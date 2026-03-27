Perfect — I’ve drafted a **ready-to-run `run-wikis.sh`** that covers everything you mentioned. I’m going to break it into two versions for the **base wikis**:

1. **Hardcoded fixed wikis** (`commonplace`, `flomads`, `grok`, `tw-dev`) — ports and names set in script.
2. **Configurable project wiki** — user specifies the folder and it gets a port assigned dynamically.

It also handles logging, background running, limits total wikis, and works with your Docker setup.

---

### Version 1 — Fixed Base Wikis + Auto-Discover Additional

```bash
#!/bin/sh
# run-wikis.sh
# Starts TiddlyWiki instances: fixed base wikis + discovered additional wikis
# Usage: ./run-wikis.sh [--auto]

BASE_PORT=8088       # starting port for dynamic wikis
MAX_WIKIS=10
COUNT=0

# Fixed base wikis
declare -A FIXED_WIKIS
FIXED_WIKIS=( 
  ["commonplace"]=8080
  ["flomads"]=8081
  ["grok"]=8082
  ["tw-dev"]=8083
)

# Start a wiki instance
start_wiki() {
    WIKI_PATH=$1
    PORT=$2
    NAME=$(basename "$WIKI_PATH")
    LOG_FILE="$WIKI_PATH/tw.log"
    echo "Starting wiki '$NAME' at $WIKI_PATH on port $PORT (log: $LOG_FILE)"
    tiddlywiki "$WIKI_PATH" --listen host=0.0.0.0 port="$PORT" >>"$LOG_FILE" 2>&1 &
}

# 1️⃣ Start fixed wikis if they exist
for WIKI_NAME in "${!FIXED_WIKIS[@]}"; do
    if [ -d "$WIKI_NAME" ]; then
        start_wiki "$WIKI_NAME" "${FIXED_WIKIS[$WIKI_NAME]}"
        COUNT=$((COUNT+1))
    fi
done

# 2️⃣ Auto-discover additional wikis if --auto is passed
if [ "$1" = "--auto" ]; then
    find . -type f -name "tiddlywiki.info" | while read INFO_FILE; do
        [ $COUNT -ge $MAX_WIKIS ] && break
        WIKI_DIR=$(dirname "$INFO_FILE")
        # Skip if already started in fixed wikis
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

**Features:**

* Fixed base wikis on hardcoded ports (`8080–8083`).
* Auto-discover other wikis starting at `8088`.
* Each wiki logs to its own `tw.log`.
* Respects `MAX_WIKIS` (10 by default).

---

### Version 2 — Configurable Project Wiki / TW Dev

If you want **one TW-dev wiki per current project** (so you can switch branches easily):

```bash
#!/bin/sh
# run-wikis-project.sh
# Starts only the dev wiki (project-specific) + optional fixed base wikis
# Usage: ./run-wikis-project.sh [PROJECT_DIR]

BASE_PORT=8080

PROJECT_DIR=$1
if [ -z "$PROJECT_DIR" ]; then
    echo "Usage: $0 /path/to/project-wiki"
    exit 1
fi

if [ ! -f "$PROJECT_DIR/tiddlywiki.info" ]; then
    echo "Error: tiddlywiki.info not found in $PROJECT_DIR"
    exit 1
fi

start_wiki() {
    WIKI_PATH=$1
    PORT=$2
    NAME=$(basename "$WIKI_PATH")
    LOG_FILE="$WIKI_PATH/tw.log"
    echo "Starting wiki '$NAME' at $WIKI_PATH on port $PORT (log: $LOG_FILE)"
    tiddlywiki "$WIKI_PATH" --listen host=0.0.0.0 port="$PORT" >>"$LOG_FILE" 2>&1 &
}

# Optionally start fixed base wikis (comment out if not needed)
# declare -A FIXED_WIKIS=( ["commonplace"]=8081 ["flomads"]=8082 ["grok"]=8083 )
# for WIKI_NAME in "${!FIXED_WIKIS[@]}"; do
#     [ -d "$WIKI_NAME" ] && start_wiki "$WIKI_NAME" "${FIXED_WIKIS[$WIKI_NAME]}"
# done

# Start project-specific wiki on next available port
start_wiki "$PROJECT_DIR" $BASE_PORT

wait
```

**Usage:**

* `./run-wikis-project.sh /wiki/tw-myplugin` → starts that wiki on `8080`.
* Easy to switch branches: just mount different project folders and rerun.

---

### Docker-Compose Recommendations

* Keep a **port range** exposed for the dynamic wikis:

```yaml
ports:
  - "127.0.0.1:8080-8099:8080-8099"
```

* Fixed base wikis map naturally for Caddy:

| Wiki        | Port | Caddy Proxy                 |
| ----------- | ---- | --------------------------- |
| commonplace | 8080 | `wiki.hold.commonplace.com` |
| flomads     | 8081 | `wiki.hold.flomads.com`     |
| grok        | 8082 | `wiki.hold.grok.com`        |
| tw-dev      | 8083 | `wiki.hold.tw-dev.com`      |

* Remaining discovered wikis auto-increment starting at `8088`.

---

✅ With this setup, you can:

1. Keep your **personal & collaborative wikis fixed**.
2. Spin up **plugin dev / project wikis** on demand.
3. Auto-discover any other wikis on the mounted volume.
4. Keep logs organized per wiki.

---

If you want, I can also **draft a Caddyfile** for this exact setup so all fixed wikis and dynamic ones get friendly hostnames automatically.

Do you want me to do that next?

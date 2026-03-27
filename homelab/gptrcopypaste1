Got it — your idea is on the right track. You basically want **one container** to dynamically find and start multiple TiddlyWiki instances from a mounted directory, where each wiki may have its `tiddlywiki.info` in different subdirectory depths. Let’s go through a solid approach.

---

### Key Considerations

1. **Dynamic Discovery**

   * You want to recursively search for `tiddlywiki.info` files.
   * The parent folder containing that file is the actual root of the wiki instance.

2. **Port Assignment**

   * Each wiki needs a unique port. You could:

     * Start with a base port (say `8088`) and increment for additional wikis.
     * Optionally expose “base” wikis through Caddy with predefined names, while others get dynamic ports.

3. **Automatic vs Manual**

   * You could have a `--auto` flag to run all discovered wikis.
   * Otherwise, you could allow specifying which wikis to start manually.

4. **Limiting**

   * To avoid overloading the container, a limit of 10 wikis seems reasonable.

---

### Suggested Solution

* Keep **one Docker container** with Node.
* Mount `/mnt/20tb/Documents/TiddlyWiki` → `/wiki`.
* Use a shell script like `run-wikis.sh` in `/wiki`:

```bash
#!/bin/sh
# run-wikis.sh
# Usage: ./run-wikis.sh [--auto]

BASE_PORT=8088
MAX_WIKIS=10
COUNT=0

# Function to start a TiddlyWiki instance
start_wiki() {
    WIKI_PATH=$1
    PORT=$2
    echo "Starting TiddlyWiki at $WIKI_PATH on port $PORT"
    tiddlywiki "$WIKI_PATH" --listen host=0.0.0.0 port="$PORT" &
}

if [ "$1" = "--auto" ]; then
    # Find all folders containing tiddlywiki.info
    find . -type f -name "tiddlywiki.info" | while read INFO_FILE; do
        [ $COUNT -ge $MAX_WIKIS ] && break
        WIKI_DIR=$(dirname "$INFO_FILE")
        start_wiki "$WIKI_DIR" $((BASE_PORT + COUNT))
        COUNT=$((COUNT + 1))
    done
    wait
else
    echo "Run with --auto to start all wikis."
fi
```

---

### How It Works

1. Recursively finds all `tiddlywiki.info` files.
2. Determines their parent directories → actual wiki roots.
3. Launches each wiki in the background (`&`) with a unique port.
4. `wait` ensures the container keeps running with all instances active.

---

### Docker-Compose Update

```yaml
tiddlywiki:
  image: node:18-alpine
  restart: unless-stopped
  working_dir: /wiki
  command: sh -c "npm install -g tiddlywiki && sh run-wikis.sh --auto"
  ports:
    - '127.0.0.1-127.0.0.1:8088-8098:8088-8098' # Expose port range
  volumes:
    - /mnt/20tb/Documents/TiddlyWiki:/wiki
```

* The `ports` line exposes a range (8088–8098) for up to 10 wikis.
* Caddy can reverse-proxy them by port or by name if you standardize “base” wiki directories.

---

### Optional Improvements

1. **Named Wikis**

   * Map certain wiki folder names to fixed ports for easier reverse proxying.

```bash
declare -A FIXED_PORTS
FIXED_PORTS=( ["MainWiki"]=8088 ["Sandbox"]=8089 )

for WIKI_NAME in "${!FIXED_PORTS[@]}"; do
    [ -d "$WIKI_NAME" ] && start_wiki "$WIKI_NAME" "${FIXED_PORTS[$WIKI_NAME]}"
done
```

2. **Logging**

   * Redirect each wiki’s output to a file:

```bash
tiddlywiki "$WIKI_DIR" --listen host=0.0.0.0 port="$PORT" >> "$WIKI_DIR/tw.log" 2>&1 &
```

3. **Hot-Reload**

   * You could add a loop or watch script to start new wikis if added to the folder.

---

This approach keeps your container simple, dynamically discovers wikis, limits them, and works well with Caddy.

If you want, I can draft a **full ready-to-run `run-wikis.sh`** that includes:

* fixed and dynamic ports
* logging per wiki
* Caddy-friendly naming

Do you want me to do that?

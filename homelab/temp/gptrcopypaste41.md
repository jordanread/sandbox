Perfect! Let’s extend the dashboard so it dynamically lists **all your TiddlyWiki instances**, each on its own port, and integrates with Caddy automatically. I’ll break it into **three parts**:

1. **TiddlyWiki discovery & container starter script**
2. **Dynamic dashboard HTML generation**
3. **Caddy config auto-update**

---

## **1️⃣ TiddlyWiki Discovery & Container Starter Script**

```bash
#!/usr/bin/env bash
# File: /opt/thehold/core/tw-start.sh
# Purpose: Discover all TiddlyWiki instances and start them in Docker containers

set -euo pipefail

TW_BASE=/mnt/20tb/TiddlyWiki
BASE_PORT=8088
MAX_WIKIS=10
CADDYFILE=/opt/thehold/core/Caddyfile

mkdir -p /opt/thehold/core/tw-containers

echo "Starting TiddlyWiki instances..."
> "$CADDYFILE"  # Reset Caddyfile

# Add global Caddy settings
cat <<EOF >> "$CADDYFILE"
{
  email webmaster@flomads.com
  acme_ca https://acme-v02.api.letsencrypt.org/directory
}
EOF

PORT=$BASE_PORT
INDEX_HTML=/opt/thehold/core/tw-dashboard.html

# Discover wikis
find "$TW_BASE" -type f -name tiddlywiki.info | while read -r TWINFO; do
    if (( PORT >= BASE_PORT + MAX_WIKIS )); then
        echo "Max number of wikis ($MAX_WIKIS) reached. Skipping further."
        break
    fi

    WIKI_DIR=$(dirname "$TWINFO")
    WIKI_NAME=$(basename "$WIKI_DIR")
    CONTAINER_NAME="tw-$WIKI_NAME"

    echo "Starting $WIKI_NAME at port $PORT..."

    # Start container
    docker run -d --name "$CONTAINER_NAME" \
        -v "$WIKI_DIR:/wiki" \
        -p "$PORT:8080" \
        node:18-alpine \
        sh -c "npm install -g tiddlywiki && tiddlywiki /wiki --listen host=0.0.0.0 port=8080"

    # Add Caddy reverse proxy
    echo "$WIKI_NAME.hold.flomads.com {" >> "$CADDYFILE"
    echo "  reverse_proxy 127.0.0.1:$PORT" >> "$CADDYFILE"
    echo "}" >> "$CADDYFILE"
    echo "" >> "$CADDYFILE"

    PORT=$((PORT + 1))
done

echo "All discovered TiddlyWiki instances are started."
echo "Caddyfile updated at $CADDYFILE"

# Generate dashboard with all TiddlyWiki links
cat <<EOF > "$INDEX_HTML"
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>TheHold TiddlyWiki Dashboard</title>
<style>
  body { font-family: sans-serif; margin: 1rem; }
  .wiki-card { margin: 1rem 0; padding: 1rem; border: 1px solid #ccc; border-radius: 8px; }
  a { color: #0077b6; text-decoration: none; }
  a:hover { text-decoration: underline; }
</style>
</head>
<body>
<h1>⚓ TheHold TiddlyWiki Dashboard</h1>
EOF

# Append links for each wiki
PORT=$BASE_PORT
find "$TW_BASE" -type f -name tiddlywiki.info | while read -r TWINFO; do
    WIKI_DIR=$(dirname "$TWINFO")
    WIKI_NAME=$(basename "$WIKI_DIR")
    cat <<EOL >> "$INDEX_HTML"
<div class="wiki-card">
  <h2>$WIKI_NAME</h2>
  <a href="http://$WIKI_NAME.hold.flomads.com" target="_blank">Open $WIKI_NAME</a>
</div>
EOL
    PORT=$((PORT + 1))
done

echo "</body></html>" >> "$INDEX_HTML"

echo "Dashboard generated at $INDEX_HTML"
```

**Features of this script:**

* Discovers **all TiddlyWiki instances** by `tiddlywiki.info`.
* Starts each wiki in a Docker container on incremented ports.
* Generates **Caddy reverse proxy config** for `*.hold.flomads.com`.
* Builds a **dashboard HTML** listing all wikis with clickable links.

---

## **2️⃣ Auto Caddy Reload**

After running `tw-start.sh`, reload Caddy to pick up new instances:

```bash
sudo docker run --rm -v /opt/thehold/core/Caddyfile:/etc/caddy/Caddyfile -p 80:80 -p 443:443 caddy:2 caddy reload
```

Or if you already have a persistent Caddy container, mount the updated `Caddyfile` and send a reload signal:

```bash
docker exec caddy caddy reload --config /etc/caddy/Caddyfile
```

---

## **3️⃣ How It Fits Together**

* **Dashboard:** Serves as the landing page with links to every TiddlyWiki instance.
* **Caddy:** Reverse-proxies each wiki to `wiki-name.hold.flomads.com`.
* **Docker:** Each wiki gets its own container, isolated, with dynamic port allocation.

> You can now drop a new wiki folder in `/mnt/20tb/TiddlyWiki` with a `tiddlywiki.info` and just rerun `tw-start.sh`. Everything updates automatically.

---

If you want, the **next step** could be **integrating this dashboard into the master TheHold dashboard**, so it shows **core services + media + dynamic TiddlyWiki links** all in one page, while keeping the light/dark mode and the nautical styling.

Do you want me to do that next?

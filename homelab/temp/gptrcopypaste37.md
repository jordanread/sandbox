Perfect — I can enhance the TiddlyWiki + Caddy setup so that the script will **scan for all TiddlyWiki instances**, then **prompt you for each one**:

* Do you want to expose it via Caddy?
* If yes, it assigns the next available port automatically.
* Only selected wikis are added to the Caddyfile.

Here’s the updated **Phase 5 + Phase 6 snippet** for the unified `hold-setup.sh`. You can drop it in place of the previous TW/Caddy section:

```bash
# ---------------------------------------
# PHASE 5: TiddlyWiki Multi-instance Container (Interactive)
# ---------------------------------------
if confirm "Phase 5: Setup TiddlyWiki multi-instance container?"; then
    TW_SCRIPT="$TW_ROOT/run-selected-wikis.sh"
    mkdir -p "$TW_ROOT"

    cat <<'EOF' > $TW_SCRIPT
#!/usr/bin/env bash
# Dynamically start selected TiddlyWiki instances
PORT=8088
for DIR in $(find . -mindepth 1 -maxdepth 2 -type f -name "tiddlywiki.info"); do
    WIKI_DIR=$(dirname "$DIR")
    NAME=$(basename "$WIKI_DIR" | tr '[:upper:]' '[:lower:]')
    read -p "Start wiki '$NAME'? [y/N]: " START
    if [[ "$START" =~ ^[Yy]$ ]]; then
        echo "Starting wiki $NAME on port $PORT..."
        tiddlywiki "$WIKI_DIR" --listen host=0.0.0.0 port=$PORT &
        PORT=$((PORT+1))
    else
        echo "Skipping wiki $NAME"
    fi
done
wait
EOF

    chmod +x $TW_SCRIPT

    # Docker Compose for TiddlyWiki
    TW_COMPOSE="$THEHOLD_ROOT/tiddlywiki/docker-compose.yml"
    cat <<EOF > $TW_COMPOSE
version: "3.9"
services:
  tiddlywiki:
    image: node:18-alpine
    container_name: tiddlywiki
    restart: unless-stopped
    working_dir: /wikis
    command: sh ./run-selected-wikis.sh
    volumes:
      - $TW_ROOT:/wikis
    ports:
      - "8088-8098:8088-8098"
EOF

    docker compose -f $TW_COMPOSE up -d
fi

# ---------------------------------------
# PHASE 6: Caddy Reverse Proxy Auto-config (Interactive)
# ---------------------------------------
if confirm "Phase 6: Setup Caddy reverse proxy for selected wikis?"; then
    read -p "Enter base domain [hold.flomads.com]: " BASE_DOMAIN
    BASE_DOMAIN=${BASE_DOMAIN:-hold.flomads.com}

    CADDY_ROOT="$THEHOLD_ROOT/caddy"
    mkdir -p "$CADDY_ROOT"
    CADDYFILE="$CADDY_ROOT/Caddyfile"
    echo "# Auto-generated Caddyfile for TiddlyWiki instances" > "$CADDYFILE"

    PORT=8088
    find "$TW_ROOT" -mindepth 1 -maxdepth 2 -type f -name "tiddlywiki.info" | while read INFO_FILE; do
        WIKI_DIR=$(dirname "$INFO_FILE")
        NAME=$(basename "$WIKI_DIR" | tr '[:upper:]' '[:lower:]')

        read -p "Expose wiki '$NAME' via Caddy? [y/N]: " EXPOSE
        if [[ "$EXPOSE" =~ ^[Yy]$ ]]; then
            SUBDOMAIN="$NAME.$BASE_DOMAIN"
            cat <<EOF >> "$CADDYFILE"
$SUBDOMAIN {
    reverse_proxy 127.0.0.1:$PORT
    encode gzip
}
EOF
            echo "Wiki $NAME will be accessible at https://$SUBDOMAIN"
            PORT=$((PORT+1))
        fi
    done

    echo "---- Installing Caddy Docker ----"
    docker pull caddy:latest

    cat <<EOF > "$CADDY_ROOT/docker-compose.yml"
version: "3.9"
services:
  caddy:
    image: caddy:latest
    container_name: caddy
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - $CADDYFILE:/etc/caddy/Caddyfile
      - $CADDY_ROOT/data:/data
      - $CADDY_ROOT/config:/config
EOF

    docker compose -f "$CADDY_ROOT/docker-compose.yml" up -d
fi
```

---

### ✅ **Key Enhancements**

1. **Interactive wiki selection**: Only wikis you want are started and proxied.
2. **Automatic port assignment**: Ports start at `8088` and increment for each selected wiki.
3. **Caddy only proxies selected wikis**: Avoids exposing everything.
4. **Subdomains auto-generated**: `wiki-name.hold.flomads.com` for each selected wiki.

---

If you want, I can **merge this into the full `hold-setup.sh`**, so the entire script (all phases) is ready to run as one interactive bootstrap.

Do you want me to do that next?

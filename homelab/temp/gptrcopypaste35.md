Perfect — we can extend your `hold-setup.sh` so that after the TiddlyWiki containers are started, it **dynamically generates a Caddyfile** for all running wikis. The rules:

* Each wiki gets a subdomain like `wikename.hold.flomads.com`.
* The script will **ask for a base domain**, defaulting to `hold.flomads.com`.
* Self-signed certs by default; optionally later you could hook in LetsEncrypt.
* Caddy will reverse-proxy each wiki to the port its container exposes.

Here’s the updated **Caddy section** added to the script:

```bash
# ---------------------------------------
# PHASE 3: Caddy Reverse Proxy (auto-config)
# ---------------------------------------
if confirm "Phase 3: Caddy Reverse Proxy?"; then
    echo "---- Caddy Reverse Proxy ----"

    read -p "Enter base domain for wikis [hold.flomads.com]: " BASE_DOMAIN
    BASE_DOMAIN=${BASE_DOMAIN:-hold.flomads.com}

    CADDY_ROOT="$THEHOLD_ROOT/caddy"
    mkdir -p "$CADDY_ROOT"
    CADDYFILE="$CADDY_ROOT/Caddyfile"

    echo "# Auto-generated Caddyfile for TiddlyWiki instances" > "$CADDYFILE"

    PORT=8088
    find "$TW_ROOT" -mindepth 1 -maxdepth 2 -type f -name "tiddlywiki.info" | while read INFO_FILE; do
        WIKI_DIR=$(dirname "$INFO_FILE")
        NAME=$(basename "$WIKI_DIR" | tr '[:upper:]' '[:lower:]')
        SUBDOMAIN="$NAME.$BASE_DOMAIN"

        cat <<EOF >> "$CADDYFILE"
$SUBDOMAIN {
    reverse_proxy 127.0.0.1:$PORT
    encode gzip
}
EOF
        PORT=$((PORT+1))
    done

    echo "---- Installing Caddy Docker ----"
    docker pull caddy:latest

    # Minimal docker-compose for Caddy
    cat <<EOF > "$THEHOLD_ROOT/caddy/docker-compose.yml"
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
      - $THEHOLD_ROOT/caddy/data:/data
      - $THEHOLD_ROOT/caddy/config:/config
EOF

    docker compose -f "$THEHOLD_ROOT/caddy/docker-compose.yml" up -d
    echo "Caddy running. Access your wikis via http(s)://<wikename>.$BASE_DOMAIN"
fi
```

### **How it works**

1. Scans `$TW_ROOT` for TiddlyWiki instances.
2. Creates a reverse-proxy entry for each running wiki.
3. Exposes ports 80/443 on the host.
4. Generates a simple gzip-enabled proxy.

⚡ **Note:** self-signed certs are used automatically if you don’t configure LetsEncrypt; Caddy will manage them in `/data` and `/config`.

---

If you want, I can **merge this directly into the full `hold-setup.sh`** so you have one single script that does all phases **with interactive prompts**, TiddlyWiki multi-instance, and automatic Caddy config.

Do you want me to produce that full unified script next?

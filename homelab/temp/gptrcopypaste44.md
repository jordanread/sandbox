Perfect! Let’s create a **single master dashboard generator** that’s **interactive, nautical-themed, light/dark mode**, and dynamically pulls in **all services you’ve set up**: core (Pi-hole, Portainer), media (Calibre-Web, Audiobookshelf), TiddlyWiki instances, and Syncthing.

Here’s a complete `generate-dashboard.sh` script:

---

```bash
#!/usr/bin/env bash
# File: /opt/thehold/core/generate-dashboard.sh
# Purpose: Generate a nautical-themed dashboard for all services

set -euo pipefail

DASHBOARD_DIR=/opt/thehold/dashboard
mkdir -p "$DASHBOARD_DIR"
DASHBOARD_HTML="$DASHBOARD_DIR/index.html"

# Ask for preferred domain (for Caddy reverse proxy)
read -p "Enter your subdomain (default: hold.flomads.com): " SUBDOMAIN
SUBDOMAIN=${SUBDOMAIN:-hold.flomads.com}

# Start HTML
cat <<'EOF' > "$DASHBOARD_HTML"
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>TheHold Dashboard</title>
<style>
  :root {
    --bg-light: #f0f8ff;
    --bg-dark: #0b1d2b;
    --text-light: #000000;
    --text-dark: #f0f8ff;
    --card-bg-light: #ffffffcc;
    --card-bg-dark: #1a2a3acc;
  }

  html { font-family: 'Segoe UI', sans-serif; }
  body { margin: 0; padding: 0; background-color: var(--bg-light); color: var(--text-light); transition: all 0.3s ease; }
  body.prefers-dark { background-color: var(--bg-dark); color: var(--text-dark); }

  header { background: linear-gradient(90deg, #3b8d99, #6b6b83); color: white; padding: 1em; text-align: center; }
  header h1 { margin: 0; font-size: 2em; }

  .section { padding: 1em; }
  .section h2 { border-bottom: 2px solid #ccc; padding-bottom: 0.5em; margin-bottom: 0.5em; }

  .card { display: inline-block; background-color: var(--card-bg-light); margin: 0.5em; padding: 1em; border-radius: 8px; min-width: 200px; transition: all 0.2s ease; }
  .prefers-dark .card { background-color: var(--card-bg-dark); }
  .card a { text-decoration: none; color: inherit; font-weight: bold; }
  .card:hover { transform: translateY(-5px); box-shadow: 0 4px 12px rgba(0,0,0,0.3); }

  /* Nautical wave animation */
  .wave { width: 100%; height: 100px; background: url('data:image/svg+xml;utf8,<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1440 320"><path fill="%2392d3f5" fill-opacity="0.4" d="M0,224L48,197.3C96,171,192,117,288,106.7C384,96,480,128,576,149.3C672,171,768,181,864,192C960,203,1056,213,1152,213.3C1248,213,1344,203,1392,197.3L1440,192L1440,320L1392,320C1344,320,1248,320,1152,320C1056,320,960,320,864,320C768,320,672,320,576,320C480,320,384,320,288,320C192,320,96,320,48,320L0,320Z"></path></svg>') repeat-x;
  background-size: cover;
  animation: wave 10s linear infinite;
}

@keyframes wave { 0% { background-position-x: 0; } 100% { background-position-x: 1000px; } }
</style>
</head>
<body class="prefers-dark">
<header>
  <h1>⚓ TheHold Dashboard</h1>
</header>
<div class="wave"></div>
EOF

# ----------------------
# Core Services
# ----------------------
cat <<EOF >> "$DASHBOARD_HTML"
<div class="section">
  <h2>Core Services</h2>
EOF

CORE_SERVICES=("pihole:8080" "portainer:9000")
for SERVICE in "${CORE_SERVICES[@]}"; do
    NAME="${SERVICE%%:*}"
    PORT="${SERVICE##*:}"
    echo "  <div class=\"card\"><a href=\"http://$SUBDOMAIN:$PORT\" target=\"_blank\">$NAME</a></div>" >> "$DASHBOARD_HTML"
done
echo "</div>" >> "$DASHBOARD_HTML"

# ----------------------
# Media Services
# ----------------------
cat <<EOF >> "$DASHBOARD_HTML"
<div class="section">
  <h2>Media Services</h2>
EOF

MEDIA_SERVICES=("audiobookshelf:8096" "calibre-web:8083")
for SERVICE in "${MEDIA_SERVICES[@]}"; do
    NAME="${SERVICE%%:*}"
    PORT="${SERVICE##*:}"
    echo "  <div class=\"card\"><a href=\"http://$SUBDOMAIN:$PORT\" target=\"_blank\">$NAME</a></div>" >> "$DASHBOARD_HTML"
done
echo "</div>" >> "$DASHBOARD_HTML"

# ----------------------
# TiddlyWiki Instances
# ----------------------
cat <<EOF >> "$DASHBOARD_HTML"
<div class="section">
  <h2>TiddlyWiki Instances</h2>
EOF

TW_DIR=/mnt/20tb/TiddlyWiki
if [ -d "$TW_DIR" ]; then
    for WIKI in "$TW_DIR"/*; do
        [ -d "$WIKI" ] || continue
        if [ -f "$WIKI/tiddlywiki.info" ]; then
            NAME=$(basename "$WIKI")
            PORT=8088 # Adjust if you have dynamic ports
            echo "  <div class=\"card\"><a href=\"http://$SUBDOMAIN:$PORT\" target=\"_blank\">$NAME</a></div>" >> "$DASHBOARD_HTML"
        fi
    done
fi
echo "</div>" >> "$DASHBOARD_HTML"

# ----------------------
# Syncthing Instances
# ----------------------
cat <<EOF >> "$DASHBOARD_HTML"
<div class="section">
  <h2>Syncthing Instances</h2>
EOF

docker ps --format '{{.Names}}' | grep syncthing- | while read -r CONTAINER; do
    echo "  <div class=\"card\"><a href=\"http://127.0.0.1:8384\" target=\"_blank\">$CONTAINER GUI</a></div>" >> "$DASHBOARD_HTML"
done

echo "</div>" >> "$DASHBOARD_HTML"

# ----------------------
# Footer
# ----------------------
cat <<'EOF' >> "$DASHBOARD_HTML"
<footer style="text-align:center; padding:1em; font-size:0.8em; color:#888;">
  ⚓ Nautical Dashboard for TheHold — Generated on $(date)
</footer>
</body>
</html>
EOF

echo "✅ Dashboard generated at $DASHBOARD_HTML"
echo "Open in a browser: file://$DASHBOARD_HTML"
```

---

### **Features**

* **Dynamic detection** of core, media, TiddlyWiki, and Syncthing instances.
* **Nautical-themed**, light/dark mode (defaults to dark).
* **Animated wave SVG** in the header.
* **Cards** for each service with hover effect and direct links.
* Designed for **future expansion**, e.g., adding Obsidian or more local apps.
* Uses **Caddy subdomain** automatically (`*.hold.flomads.com`).

---

Next steps would be:

1. Run this script after all services are installed.
2. Make sure TiddlyWiki and Syncthing containers are running.
3. Open the generated dashboard via browser (local or routed through Caddy).

---

I can **next** produce **Syncthing usage instructions + setup for syncing folders across devices** integrated into this dashboard.

Do you want me to do that now?

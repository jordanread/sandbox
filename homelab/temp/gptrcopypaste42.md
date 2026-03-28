Perfect! Let’s build **TheHold master dashboard**—everything in **one page**: core services, media services, and all dynamic TiddlyWiki instances—complete with **light/dark mode** and a **nautical theme**.

---

## **1️⃣ Master Dashboard Generation Script**

We'll create a script that generates `/opt/thehold/core/thehold-dashboard.html`.

```bash
#!/usr/bin/env bash
# File: /opt/thehold/core/generate-dashboard.sh
# Purpose: Generate master TheHold dashboard with links to all services

set -euo pipefail

DASHBOARD_HTML=/opt/thehold/core/thehold-dashboard.html
TW_BASE=/mnt/20tb/TiddlyWiki

cat <<'EOF' > "$DASHBOARD_HTML"
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>⚓ TheHold Dashboard</title>
<style>
  :root {
    --bg-light: #f4f4f8;
    --bg-dark: #0d1b2a;
    --text-light: #0d1b2a;
    --text-dark: #f4f4f8;
    --accent: #0077b6;
  }
  html[data-theme="dark"] { background-color: var(--bg-dark); color: var(--text-dark); }
  html[data-theme="light"] { background-color: var(--bg-light); color: var(--text-light); }
  body { font-family: sans-serif; margin: 1rem; transition: background-color 0.5s, color 0.5s; }
  h1 { text-align: center; }
  .section { margin: 2rem 0; }
  .card { border: 1px solid #ccc; border-radius: 8px; padding: 1rem; margin: 0.5rem 0; transition: transform 0.2s; }
  .card:hover { transform: translateY(-3px); }
  a { color: var(--accent); text-decoration: none; }
  a:hover { text-decoration: underline; }
  .toggle-theme { position: fixed; top: 1rem; right: 1rem; cursor: pointer; font-weight: bold; }
  /* Nautical SVG animation */
  .anchor { width: 50px; height: 50px; margin: 0 auto; display: block; animation: float 3s ease-in-out infinite alternate; }
  @keyframes float { 0% { transform: translateY(0); } 100% { transform: translateY(-10px); } }
</style>
<script>
  // Respect prefers-color-scheme
  const prefersDark = window.matchMedia('(prefers-color-scheme: dark)').matches;
  document.documentElement.setAttribute('data-theme', prefersDark ? 'dark' : 'light');

  function toggleTheme() {
    const current = document.documentElement.getAttribute('data-theme');
    document.documentElement.setAttribute('data-theme', current === 'dark' ? 'light' : 'dark');
  }
</script>
</head>
<body>
<button class="toggle-theme" onclick="toggleTheme()">Toggle Theme</button>
<h1>⚓ TheHold Dashboard</h1>
<img src="data:image/svg+xml;utf8,
<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64'>
<path d='M32 2 L28 14 H36 L32 2 Z M32 14 V62' stroke='%230077b6' stroke-width='2' fill='none'/>
</svg>" class="anchor">
EOF

# ---------------------------
# 1. Core Services
# ---------------------------
cat <<EOF >> "$DASHBOARD_HTML"
<div class="section">
  <h2>Core Services</h2>
  <div class="card"><a href="http://192.168.8.10:8080/admin" target="_blank">Pi-hole Admin</a></div>
  <div class="card"><a href="http://192.168.8.10:9000" target="_blank">Portainer</a></div>
</div>
EOF

# ---------------------------
# 2. Media Services
# ---------------------------
cat <<EOF >> "$DASHBOARD_HTML"
<div class="section">
  <h2>Media Services</h2>
  <div class="card"><a href="http://192.168.8.10:8096" target="_blank">Audiobookshelf</a></div>
  <div class="card"><a href="http://192.168.8.10:8083" target="_blank">Calibre-Web</a></div>
</div>
EOF

# ---------------------------
# 3. TiddlyWiki Instances
# ---------------------------
cat <<EOF >> "$DASHBOARD_HTML"
<div class="section">
  <h2>TiddlyWiki Instances</h2>
EOF

# Enumerate TW instances dynamically
PORT=8088
find "$TW_BASE" -type f -name tiddlywiki.info | while read -r TWINFO; do
    WIKI_DIR=$(dirname "$TWINFO")
    WIKI_NAME=$(basename "$WIKI_DIR")
    echo "  <div class=\"card\"><a href=\"http://$WIKI_NAME.hold.flomads.com\" target=\"_blank\">$WIKI_NAME</a></div>" >> "$DASHBOARD_HTML"
    PORT=$((PORT+1))
done

# Close body/html
echo "</div></body></html>" >> "$DASHBOARD_HTML"

echo "✅ Master dashboard generated at $DASHBOARD_HTML"
```

**Features of this dashboard:**

* **Core services**: Pi-hole, Portainer
* **Media services**: Audiobookshelf, Calibre-Web
* **TiddlyWiki instances**: Dynamically detected
* **Light/dark toggle** and respects system preference
* **Nautical animated SVG anchor** for visual flair

---

## **2️⃣ How It Integrates With TiddlyWiki Script**

1. Run `tw-start.sh` → starts all TW containers and generates individual dashboard.
2. Run `generate-dashboard.sh` → master dashboard with core + media + TW links.
3. Open in browser: `http://hold.flomads.com/thehold-dashboard.html`

---

## **Next Step: Syncthing Integration**

For **Syncthing**, the plan:

* Each device will have its config on `/opt/thehold/data/syncthing/$DEVICE`.
* Docker container per device: exposes GUI on unique port, API secured by token.
* Script to **start syncthing instances**, optionally auto-discover folders to sync (e.g., `/mnt/20tb/TiddlyWiki` and media folders).
* Add links to dashboard dynamically.

I can draft the **Syncthing setup script next**, including:

* Docker-compose template
* Folder discovery wizard
* Integration into this dashboard

---

Do you want me to **generate the Syncthing script and its dashboard links next**?

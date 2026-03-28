Nice — let’s turn that into a **clean, production-ready media + utility stack** that fits what you’re building (self-hosted, persistent, low maintenance, no surprises).

I’ll keep it **practical, minimal, and extensible**.

---

# 🧱 Recommended Structure

```bash
thehold/
├── docker-compose.yml
├── .env
├── data/
│   ├── pihole/
│   ├── dnsmasq/
│   ├── calibre/
│   ├── caddy/
```

---

# 1️⃣ `.env` (central config)

```bash
# Timezone
TZ=America/New_York

# Pi-hole
PIHOLE_WEBPASSWORD=change_this_now

# UID/GID (important for file permissions)
PUID=1000
PGID=1000
```

---

# 2️⃣ Production `docker-compose.yml`

```yaml
version: "3.9"

services:

  caddy:
    image: caddy:2-alpine
    container_name: caddy
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./Caddyfile:/etc/caddy/Caddyfile
      - ./data/caddy:/data
      - ./data/caddy_config:/config
      - /mnt/20tb/Documents/TiddlyWiki:/wiki
    environment:
      - TZ=${TZ}

  pihole:
    image: pihole/pihole:latest
    container_name: pihole
    restart: unless-stopped
    network_mode: host
    environment:
      - TZ=${TZ}
      - WEBPASSWORD=${PIHOLE_WEBPASSWORD}
    volumes:
      - ./data/pihole:/etc/pihole
      - ./data/dnsmasq:/etc/dnsmasq.d

  calibre-web:
    image: lscr.io/linuxserver/calibre-web:latest
    container_name: calibre-web
    restart: unless-stopped
    ports:
      - "8085:8083"
    environment:
      - PUID=${PUID}
      - PGID=${PGID}
      - TZ=${TZ}
    volumes:
      - ./data/calibre:/config
      - /mnt/20tb/Books:/books
```

---

# 3️⃣ Why This Is “Production-Ready”

### ✅ Persistent Data Everywhere

* Nothing important lives inside containers
* Everything survives restarts, rebuilds, mistakes

---

### ✅ Pi-hole uses `network_mode: host`

This is important:

* DNS (port 53) behaves correctly
* No weird Docker networking issues
* Works reliably on LAN

⚠️ Tradeoff:

* Can’t remap ports
* But for Pi-hole, this is **the correct choice**

---

### ✅ Calibre-Web (LinuxServer image)

I specifically used:

👉 `lscr.io/linuxserver/calibre-web`

**Why:**

* Actively maintained (non-deprecated)
* Supports PUID/PGID (important for your file permissions)
* Very stable in homelab setups

---

### ✅ Caddy Persistence

```yaml
- ./data/caddy:/data
- ./data/caddy_config:/config
```

This ensures:

* TLS certs persist
* No re-issuance spam
* Works offline once certs are cached

---

# 4️⃣ Optional Improvements (You’ll Probably Want Soon)

### 🔹 Add Healthchecks

Example:

```yaml
healthcheck:
  test: ["CMD", "curl", "-f", "http://localhost"]
  interval: 30s
  timeout: 10s
  retries: 3
```

---

### 🔹 Add Watchtower (auto updates)

```yaml
watchtower:
  image: containrrr/watchtower
  restart: unless-stopped
  volumes:
    - /var/run/docker.sock:/var/run/docker.sock
```

👉 Keeps images updated automatically
👉 Optional, but nice

---

### 🔹 Internal Docker Network (optional refinement)

Right now:

* Caddy talks via `localhost`

Later you might switch to:

```yaml
networks:
  internal:
```

And use:

```caddyfile
reverse_proxy tiddlywiki:8080
```

Cleaner + avoids localhost ambiguity.

---

# 5️⃣ Startup Flow

```bash
docker-compose up -d
```

Then:

* Pi-hole → `http://<host>/admin`
* Calibre → `http://<host>:8085`
* Caddy → handles domains

---

# 6️⃣ Common Gotchas (Saving You Time)

### 🔸 Permissions issues (very common)

If Calibre or others can’t write:

```bash
chown -R 1000:1000 ./data
```

---

### 🔸 Pi-hole not resolving DNS

Make sure your device/router points DNS to:

```
<your-server-ip>
```

---

### 🔸 Port conflicts

* Pi-hole uses port 80 via host mode
* Caddy also uses 80/443

👉 If conflict happens:

* Move Pi-hole web UI:

```yaml
- WEB_PORT=8081
```

---

# TL;DR

This version gives you:

* Stable, persistent services
* Clean separation of config/data
* No surprise resets
* Compatible with your TiddlyWiki + Caddy setup

---

If you want next step, I can help you:

👉 Merge this with your **TiddlyWiki stack cleanly (shared network + Caddy routing)**
👉 Or design a **single unified compose file for your entire homelab (“TheHold”)**

Just say the word.

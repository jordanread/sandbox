Perfect — here’s a **Caddyfile setup** that matches your Docker TiddlyWiki container setup, handling both **fixed base wikis** and **dynamic wikis** with incremented ports. This assumes you have Caddy running on the host or in a separate container with network access to the TiddlyWiki container.

---

### 1️⃣ Fixed Base Wikis

```caddyfile
# Caddyfile for fixed base wikis
wiki.hold.commonplace.com {
    reverse_proxy 127.0.0.1:8080
}

wiki.hold.flomads.com {
    reverse_proxy 127.0.0.1:8081
}

wiki.hold.grok.com {
    reverse_proxy 127.0.0.1:8082
}

wiki.hold.tw-dev.com {
    reverse_proxy 127.0.0.1:8083
}
```

These map your **hardcoded fixed wikis** to friendly hostnames. Perfect for personal use, collaboration, or dev work.

---

### 2️⃣ Dynamic Wikis

For dynamic or auto-discovered wikis (ports `8088+`), you can use a **catch-all subdomain pattern**:

```caddyfile
*.wiki.hold.com {
    @dynamic {
        host_regexp {subdomain}.wiki.hold.com
    }
    reverse_proxy 127.0.0.1:{http.matchers.host_regexp.subdomain_port}
}
```

**Notes on implementation:**

* Caddy doesn’t natively auto-map wildcard subdomains to ports.
* A simple approach is to **generate this section dynamically** from your `run-wikis.sh` script:

  * When the script starts a dynamic wiki, it prints a line for Caddy like:

```bash
echo "${WIKI_NAME}.wiki.hold.com { reverse_proxy 127.0.0.1:${PORT} }" >> /etc/caddy/dynamic_wikis.caddy
```

* Then reload Caddy:

```bash
caddy reload --config /etc/caddy/Caddyfile
```

This way, each dynamically discovered wiki gets a friendly subdomain like:

```
wiki1.wiki.hold.com → port 8088
wiki2.wiki.hold.com → port 8089
...
```

---

### 3️⃣ Recommended Workflow

1. Start your TiddlyWiki container using `run-wikis.sh --auto`.
2. The script logs dynamic wiki names and ports.
3. Optionally, the script can **append a Caddyfile snippet** for dynamic wikis.
4. Reload Caddy to pick up new wikis automatically.

---

If you want, I can **update your `run-wikis.sh`** so it **automatically generates the dynamic Caddyfile snippet** for any new wiki it starts, so you can hit it immediately with friendly hostnames.

Do you want me to do that?

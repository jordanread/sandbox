Ahh yeah — this is one of those “looks weird but actually makes sense” situations.

### What’s happening

You’re hitting **ipapi**’s API, and it has **rate limiting**. The key detail:

* `curl -s https://ipapi.co/timezone` → **single lightweight endpoint**
* Your MOTD script → likely hitting **`https://ipapi.co/json` or root endpoint**

Those are treated differently.

---

## Why your script is getting rate-limited

### 1️⃣ Different endpoints = different limits

* `/timezone` → very cheap, minimal data → more lenient
* `/json` or `/` → full geolocation payload → stricter limits

Your MOTD output:

```text
{'error': True, 'reason': 'RateLimited', ...}
```

That’s exactly what `/json` returns when throttled.

---

### 2️⃣ MOTD scripts run *a lot more than you think*

Every time you:

* SSH in
* Open a new shell (depending on config)
* Possibly even via some system triggers

…it can hit the API again.

So you might be doing:

```
10–50 requests in a short window
```

Which trips the rate limiter quickly.

---

### 3️⃣ Why manual curl still works

Because:

* You’re hitting `/timezone` (cheap endpoint)
* You’re doing it **once**, not repeatedly

---

## How to fix it (cleanly)

### ✅ Option 1 — Use the lightweight endpoint in your script

Instead of:

```bash
curl -s https://ipapi.co/json
```

Use:

```bash
curl -s https://ipapi.co/timezone
```

Then your script doesn’t need to parse JSON at all.

---

### ✅ Option 2 — Add caching (best practice)

Create a simple cache file:

```bash
CACHE_FILE="/tmp/ip_timezone_cache"
CACHE_TTL=3600  # 1 hour
```

```bash
if [ -f "$CACHE_FILE" ] && [ $(($(date +%s) - $(stat -c %Y "$CACHE_FILE"))) -lt $CACHE_TTL ]; then
    DETECTED_TZ=$(cat "$CACHE_FILE")
else
    DETECTED_TZ=$(curl -s https://ipapi.co/timezone)
    echo "$DETECTED_TZ" > "$CACHE_FILE"
fi
```

👉 This avoids hammering the API every login.

---

### ✅ Option 3 — Fallback handling (important)

Handle rate-limit responses gracefully:

```bash
if echo "$DETECTED_TZ" | grep -q "RateLimited"; then
    DETECTED_TZ="Unknown"
fi
```

---

### 🚀 My recommendation for your setup

Given you’re building a **self-hosted system with intermittent WAN dependency goals**, I’d go:

* Use `/timezone`
* Add a **1-hour cache**
* Add fallback handling

This keeps:

* Fast login
* No rate-limit issues
* Minimal external dependency

---

## Subtle insight (worth knowing)

Even if you go “offline-first” later:

* This check is **non-critical**
* So treating it as **best-effort with caching** is the right design pattern

---

If you want, I can tighten your entire MOTD script into a **clean, drop-in version** that includes:

* timezone check
* zram/swap stats
* disk usage (your 20TB especially)
* service health (Caddy, TiddlyWiki, etc.)

That would fit *really* nicely with what you’re building.

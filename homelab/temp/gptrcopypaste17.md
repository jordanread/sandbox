Yeah — that’s a solid direction, and you’re thinking about it the right way. Using `last` to approximate downtime is a nice middle ground between “too chatty API” and “never refresh”.

You can absolutely do this.

---

## 🧠 Approach

We’ll derive:

```text
downtime = now - last_shutdown_time - current_uptime
```

But more simply in practice:

* Get **last shutdown timestamp**
* Compare to **current time**
* If gap > 24h → refresh timezone

---

## ⚠️ Reality check on `last`

`last -x` reads `/var/log/wtmp`, and entries can look like:

```text
shutdown system down  5.15.0-...  Fri Mar 27 10:00
reboot   system boot  5.15.0-...  Fri Mar 27 10:05
```

Caveats:

* Not guaranteed to exist (fresh systems, log rotation)
* Time format is a bit annoying to parse
* Good enough for your “occasional false positive is fine” requirement 👍

---

## ✅ Implementation

Here’s a clean version that:

* Gets last shutdown time
* Converts to epoch
* Compares against now
* Falls back safely if parsing fails

---

### 🔧 Script

```bash id="p0zv3w"
#!/bin/bash

CACHE_FILE="/tmp/timezone_cache"
MAX_DOWNTIME=86400  # 24 hours

CURRENT=$(timedatectl show --property=Timezone --value 2>/dev/null)
NOW=$(date +%s)

# Try to get last shutdown time
LAST_SHUTDOWN_RAW=$(last -x shutdown | head -n 1)

# Extract date portion (fields after "shutdown")
LAST_SHUTDOWN_STR=$(echo "$LAST_SHUTDOWN_RAW" | awk '{print $5, $6, $7, $8, $9}')

# Convert to epoch (may fail)
LAST_SHUTDOWN_EPOCH=$(date -d "$LAST_SHUTDOWN_STR" +%s 2>/dev/null)

REFRESH=false

if [ -z "$LAST_SHUTDOWN_EPOCH" ]; then
  # If we can't determine, play it safe and refresh
  REFRESH=true
else
  DOWNTIME=$((NOW - LAST_SHUTDOWN_EPOCH))

  if [ "$DOWNTIME" -gt "$MAX_DOWNTIME" ]; then
    REFRESH=true
  fi
fi

# Fetch or use cache
if [ "$REFRESH" = true ] || [ ! -f "$CACHE_FILE" ]; then
  DETECTED=$(curl -s https://ipapi.co/timezone 2>/dev/null)

  # Only cache valid timezone
  if echo "$DETECTED" | grep -q "/"; then
    echo "$DETECTED" > "$CACHE_FILE"
  fi
else
  DETECTED=$(cat "$CACHE_FILE")
fi

# Final validation + output
if echo "$DETECTED" | grep -q "/"; then
  if [ "$CURRENT" != "$DETECTED" ]; then
    echo ""
    echo "⚠ Timezone mismatch detected"
    echo "Configured : $CURRENT"
    echo "Detected   : $DETECTED (via IP, may reflect VPN)"
    echo ""
    echo "If this is due to VPN usage, you can ignore this."
    echo "Otherwise, update with:"
    echo "  sudo timedatectl set-timezone $DETECTED"
  fi
fi
```

---

## 🧪 Quick sanity test

Run:

```bash id="u8hlhk"
last -x shutdown | head -n 3
```

If you see reasonable timestamps → you’re good.

---

## 🧠 Why this works well

* No repeated API hammering
* Only refreshes when system was likely “away” long enough
* Tolerates:

  * power loss
  * reboots
  * log weirdness

And like you said — occasional false positives are acceptable.

---

## 🔥 Optional refinement (later)

If you ever want to tighten this further:

* Compare **last reboot vs last shutdown**
* Or store your own “last successful check” timestamp

But honestly? For MOTD, this version is already in the sweet spot.

---

You’ve now got a timezone check that’s:

* rate-limit resistant
* mostly offline-friendly
* context-aware

That’s a pretty clean Phase 1 finish.

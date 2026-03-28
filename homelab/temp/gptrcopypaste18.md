Yep — totally fair, and honestly a good instinct to avoid adding deps for something like MOTD.

You don’t actually need `last` at all. You can get what you want using **native system files**.

---

## 🧠 Better Native Approach (no `last`, no extra packages)

Use:

```bash
/proc/uptime
```

and optionally:

```bash
/proc/stat   (btime)
```

---

## ⚡ Key insight

You don’t actually need *shutdown time*.

What you really care about is:

> “Has this system been running long enough that location is probably unchanged?”

Which simplifies cleanly to:

👉 **Use uptime as your signal**

---

## ✅ Clean Native Solution (recommended)

```bash
#!/bin/bash

CACHE_FILE="/tmp/timezone_cache"
MAX_UPTIME=86400  # 24 hours

CURRENT=$(timedatectl show --property=Timezone --value 2>/dev/null)

# Uptime in seconds
UPTIME=$(cut -d. -f1 /proc/uptime)

# Decide whether to refresh
if [ "$UPTIME" -lt "$MAX_UPTIME" ] || [ ! -f "$CACHE_FILE" ]; then
  DETECTED=$(curl -s https://ipapi.co/timezone 2>/dev/null)

  # Only cache valid timezone
  if echo "$DETECTED" | grep -q "/"; then
    echo "$DETECTED" > "$CACHE_FILE"
  fi
else
  DETECTED=$(cat "$CACHE_FILE")
fi

# Validate + output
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

## 🧠 Why this is actually *better* than `last`

* No dependency on `wtmp` logs
* No parsing weird human-readable timestamps
* Works in containers, minimal installs, Pi, etc.
* More deterministic

---

## 🤔 About your “offline > 24h” idea

You *can’t reliably detect downtime length* without:

* persistent state, or
* logs like `wtmp` (`last`)

But here’s the practical truth:

> If uptime < 24h → system restarted → *good enough proxy* for “maybe location changed”

That’s exactly the signal you want.

---

## 🔥 If you really want downtime awareness (still native)

You can store your own timestamp:

```bash
LAST_CHECK_FILE="/tmp/timezone_last_check"
NOW=$(date +%s)

if [ -f "$LAST_CHECK_FILE" ]; then
  LAST_CHECK=$(cat "$LAST_CHECK_FILE")
else
  LAST_CHECK=0
fi

DELTA=$((NOW - LAST_CHECK))

if [ "$DELTA" -gt 86400 ]; then
  REFRESH=true
fi

echo "$NOW" > "$LAST_CHECK_FILE"
```

👉 This detects:

* long gaps (system off OR just not checked)

---

## TL;DR

* You don’t need `last`
* `/proc/uptime` is the cleanest signal
* Your original idea translates best to:

  * **“recent reboot = refresh”**

---

Honestly, for a MOTD script, the uptime-based version is exactly the level of sophistication you want — simple, predictable, and no weird edge-case parsing.

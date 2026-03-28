Yep — that lines up perfectly with rate limiting behavior. You’re basically seeing the API “flip” between:

```text
America/New_York
```

and

```text
{'error': True, 'reason': 'RateLimited', ...}
```

That alternating pattern is classic when:

* You’re right at the limit, or
* You’re sharing an IP with others who are also hitting the same service

So nothing is broken on your end — you just bumped into the realities of a free external API.

---

## What this means for your setup

For something like MOTD:

👉 **You don’t want a hard dependency on a flaky external call**
👉 You *definitely* don’t want random JSON blobs showing up in your login banner

So your instinct to sanity-check this was spot on.

---

## Best practical solution (for your use case)

I’d lock in this approach:

### ✅ 1. Validate the response

Only accept values that look like a timezone:

```bash
echo "$DETECTED" | grep -q "/"
```

---

### ✅ 2. Cache it (this is the real win)

This turns:

> unreliable external dependency

into:

> occasional background lookup

---

### 🔧 Clean final version (what I’d personally run)

```bash
#!/bin/bash

CACHE_FILE="/tmp/timezone_cache"
CACHE_TTL=3600

CURRENT=$(timedatectl show --property=Timezone --value 2>/dev/null)

# Get cached or fresh value
if [ -f "$CACHE_FILE" ] && [ $(($(date +%s) - $(stat -c %Y "$CACHE_FILE"))) -lt $CACHE_TTL ]; then
  DETECTED=$(cat "$CACHE_FILE")
else
  DETECTED=$(curl -s https://ipapi.co/timezone 2>/dev/null)
  echo "$DETECTED" > "$CACHE_FILE"
fi

# Validate response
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

## Subtle improvement (optional but nice)

If you want to be extra clean:

* Only update cache if valid:

```bash
if echo "$DETECTED" | grep -q "/"; then
  echo "$DETECTED" > "$CACHE_FILE"
fi
```

---

## Big picture takeaway

You just hit a really common self-hosting lesson:

> External APIs are fine for *hints*, but never for *truth*

And you handled it exactly right — noticed weird behavior, tested it, confirmed it.

---

When you come back for phase 2/3, this kind of thinking is going to pay off a lot (especially once you start wiring more services together).

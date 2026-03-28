Yeah, that *is* odd at first glance — but there’s a subtle shell/MOTD behavior behind it.

You’re absolutely right that:

```bash
DETECTED=$(curl -s https://ipapi.co/timezone 2>/dev/null)
```

**should only return something like:**

```
America/New_York
```

So why are you seeing:

```
{'error': True, 'reason': 'RateLimited', ...}
```

---

## 🔍 What’s actually happening

### **1️⃣ Your MOTD script is being sourced, not executed**

You ran:

```bash
. /etc/update-motd.d/99-timezone-check
```

That **sources** the script into your current shell.

👉 That means:

* It inherits your current shell environment
* It may behave differently than when run by the MOTD system
* Any previously set variables/functions can interfere

---

### **2️⃣ There’s likely another call to ipapi somewhere**

That error response:

```
{'error': True, 'reason': 'RateLimited'}
```

**does NOT come from `/timezone`**
That comes from hitting:

```
https://ipapi.co/json
```

or similar.

So one of these is true:

* There’s **another `curl ipapi.co` call earlier in the script**
* Or a leftover variable like:

  ```bash
  DETECTED=$(curl -s https://ipapi.co)
  ```
* Or debugging / previous version still in the file
* Or a function/alias overriding something

---

### **3️⃣ Quick sanity check**

Run this:

```bash
curl -s https://ipapi.co/timezone
```

Then:

```bash
curl -s https://ipapi.co
```

You’ll likely see:

* First → `America/New_York`
* Second → full JSON (or rate limit error)

That confirms the mismatch.

---

## 🧪 Debug it quickly

Modify your script temporarily:

```bash
echo "DEBUG: raw response:"
curl -s https://ipapi.co/timezone
echo ""
```

Then run:

```bash
bash /etc/update-motd.d/99-timezone-check
```

⚠️ Important: use `bash`, NOT `.`

---

## 🧠 Most likely root cause

Based on what you described, the **most likely issue is**:

👉 The script still contains an **older line hitting `/json` or root endpoint**, even if you updated one part.

Very common when iterating quickly.

---

## ✅ Clean fix

Search the script:

```bash
grep -R "ipapi" /etc/update-motd.d/99-timezone-check
```

Make sure **only this exists**:

```bash
curl -s https://ipapi.co/timezone
```

Nothing else.

---

## ⚠️ Bonus gotcha (worth knowing)

Even if your script is correct:

* MOTD can run multiple scripts in `/etc/update-motd.d/`
* Another script could also be calling ipapi

Check:

```bash
ls /etc/update-motd.d/
```

Then:

```bash
grep -R "ipapi" /etc/update-motd.d/
```

---

## TL;DR

* `/timezone` does NOT return JSON errors → something else is calling a different endpoint
* Sourcing (`.`) vs executing (`bash`) can mask issues
* You almost certainly have a **second ipapi call somewhere**

---

If you paste your MOTD script, I can spot it immediately — this kind of bug usually jumps out once you see the full file.

Great questions — these are exactly the kinds of details that matter once you start living with a compose stack.

---

## **1️⃣ Why no `container_name`?**

This is actually intentional (and generally recommended).

### **Why I left it out**

Docker Compose automatically names containers like:

```
<project>_<service>_1
```

Example:

```
thehold_caddy_1
thehold_tiddlywiki_1
```

### **Benefits of NOT setting `container_name`**

* ✅ Avoids naming collisions if you run multiple stacks
* ✅ Lets Compose scale services (`--scale`) if you ever want to
* ✅ Keeps networking clean (services can reference each other by service name anyway)

### **When you *should* use it**

* You want predictable names for scripts/logging
* You’re integrating with something external that expects a fixed name

👉 In your case: totally fine to add them if you prefer clarity, e.g.:

```yaml
container_name: tiddlywiki
```

Just know you’re trading a bit of flexibility for convenience.

---

## **2️⃣ Why do Pi-hole and Calibre-Web only have `environment`?**

That usually means those services rely heavily on **image defaults**.

### **Pi-hole**

Typical images (like `pihole/pihole`) expect config via environment variables:

* timezone
* web password
* DNS settings

Everything else is baked into the image.

### **Calibre-Web**

Same idea:

* Minimal config needed to start
* Most setup is done via the web UI after launch

### **What’s missing (and you’ll likely want)**

For real usage, both usually also need:

#### **Volumes (important!)**

```yaml
volumes:
  - ./pihole:/etc/pihole
  - ./dnsmasq.d:/etc/dnsmasq.d
```

```yaml
volumes:
  - ./calibre:/config
  - /path/to/books:/books
```

#### **Ports**

```yaml
ports:
  - "53:53/tcp"
  - "53:53/udp"
  - "80:80"
```

👉 So the short answer:

* I kept them minimal as a **template**
* You’ll almost definitely expand them with volumes + ports

---

## **3️⃣ Where does `$SELECTED_TZ` come from?**

That’s just an **environment variable placeholder** — not something Docker magically provides.

### **You define it yourself in one of three ways:**

---

### **Option A — `.env` file (best practice)**

Create a `.env` file next to your compose file:

```bash
SELECTED_TZ=America/New_York
```

Docker Compose automatically loads this.

---

### **Option B — inline in compose**

```yaml
environment:
  - TZ=America/New_York
```

---

### **Option C — export in shell**

```bash
export SELECTED_TZ=America/New_York
docker-compose up -d
```

---

### **If you don’t define it**

Docker will pass an **empty value**, which can lead to weird behavior (especially for Pi-hole).

---

## **Quick Recommendations for Your Setup**

Given your environment, I’d tighten things up like this:

### Add a `.env`

```bash
SELECTED_TZ=America/New_York
```

---

### Be explicit where it matters

* Add `container_name` for core services (optional but nice)
* Add volumes for anything storing data
* Keep dynamic stuff (like your TiddlyWiki setup) flexible

---

## **TL;DR**

* **No `container_name`** → flexibility and scalability (you can add it if you want)
* **Minimal Pi-hole / Calibre-Web configs** → relying on image defaults (you’ll expand them)
* **`$SELECTED_TZ`** → comes from your `.env`, not Docker itself

---

If you want, I can clean up that media stack into a **production-ready version** with volumes, ports, and sane defaults so you don’t run into surprises later.

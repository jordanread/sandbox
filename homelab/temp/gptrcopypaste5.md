Absolutely — let’s break it down step by step so you see exactly what’s happening in your current setup versus a custom image.

---

### **1️⃣ How Docker Images & Containers Work**

Think of it as **two layers**:

1. **Docker image** → a **template**, read-only, like a blueprint.

   * Contains the OS, Node, TiddlyWiki, and any scripts you bake in.
   * Can live on your local machine or on a registry (Docker Hub, private repo).
   * You **build it once** (with `docker build`) and then use it multiple times.

2. **Docker container** → a **running instance of an image**.

   * A container has its own filesystem and memory while it’s running.
   * Changes inside the container (like installed npm packages in `/usr/local/lib`) **do not persist** unless you create a new image or mount a volume.
   * When you stop & remove the container, those changes are gone.

---

### **2️⃣ Your current setup (no custom image)**

Right now, your docker-compose is doing this:

```yaml
command: sh -c "npm install -g tiddlywiki && sh run-wikis.sh --auto"
```

Here’s what happens each time you start the container:

1. Docker uses the base image: `node:18-alpine`.
2. Container starts → **fresh filesystem**.
3. `npm install -g tiddlywiki` runs **inside this container**: it installs TiddlyWiki globally.

   * This is temporary — it only exists in this container while running.
4. `run-wikis.sh` executes, starts your wikis.
5. Container stops → **everything installed in container disappears**.

So, yes — **it reinstalls TiddlyWiki on every restart** because the container is ephemeral.

---

### **3️⃣ Using a Dockerfile / Custom Image**

If you later build a Dockerfile:

```dockerfile
FROM node:18-alpine
RUN npm install -g tiddlywiki
WORKDIR /wiki
COPY run-wikis.sh /wiki/run-wikis.sh
```

Here’s the difference:

1. You run `docker build -t my-tw-image .`.

   * Docker runs the instructions once: installs Node packages, copies scripts.
   * Produces a **new image** called `my-tw-image`.
2. Every container created from `my-tw-image` already has TiddlyWiki installed.

   * No reinstall needed on container start.
3. Container restarts → TiddlyWiki is already there because it’s baked into the image.

✅ Big benefit: faster container start, deterministic environment.

---

### **4️⃣ Where images live “in between restarts”**

* Docker images live on your **host filesystem** under Docker’s storage (usually `/var/lib/docker`).
* Containers are ephemeral instances — if removed, they vanish, but the **image stays**.
* You can list images with:

```bash
docker images
```

You’ll see all downloaded or locally built images (e.g., `node:18-alpine`, `my-tw-image`).

* Volumes are used for **persistent data** (like your `/wiki` mount). That’s why your wiki content persists across container restarts even if the container is ephemeral.

---

### TL;DR

| Concept          | Persistent? | Example                                |
| ---------------- | ----------- | -------------------------------------- |
| Docker image     | Yes         | `node:18-alpine`                       |
| Docker container | No          | container running your wikis           |
| Volume mount     | Yes         | `/mnt/20tb/Documents/TiddlyWiki:/wiki` |

Right now, every start installs TiddlyWiki into a **temporary container**, but the wiki content in `/wiki` persists because it’s mounted.

Later, if you make a **custom image**, TiddlyWiki installation is baked in, so container starts immediately without npm overhead.

---

If you like, I can now put together the **full docker-compose.yml** for your TiddlyWiki container setup, ready to run `run-wikis.sh` with ports, dynamic discovery, logging, and Caddy integration.

Do you want me to do that next?
	

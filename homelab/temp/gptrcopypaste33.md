Perfect! Let’s create a **custom Docker image for TiddlyWiki** so that when your multi-instance containers start, they **already have TiddlyWiki installed** and won’t need to hit npm or the internet. This eliminates the WAN dependency for booting instances.

Here’s how you can do it:

---

### **1. Dockerfile for TiddlyWiki**

Create a file at `$THEHOLD_DIR/tiddlywiki/Dockerfile`:

```dockerfile
# Base Node.js image
FROM node:18-alpine

# Install TiddlyWiki globally
RUN npm install -g tiddlywiki

# Create a default working directory (volume mount will override)
WORKDIR /wiki

# Default command: start TiddlyWiki in listen mode on port 8080
# This will usually be overridden by run-tw.sh
CMD ["tiddlywiki", "/wiki", "--listen", "host=0.0.0.0", "port=8080"]
```

---

### **2. Update `run-tw.sh` to use the custom image**

Replace the `docker run` line in `$THEHOLD_DIR/tiddlywiki/run-tw.sh` with:

```bash
docker run -d \
  --name "tw-$NAME" \
  -v "$INSTANCE_DIR:/wiki" \
  -p "$PORT:8080" \
  thehold/tiddlywiki:latest
```

* **thehold/tiddlywiki:latest** will be the image we build next.

---

### **3. Build the custom image**

From the `$THEHOLD_DIR/tiddlywiki` directory:

```bash
docker build -t thehold/tiddlywiki:latest .
```

This will create an image with TiddlyWiki preinstalled.

---

### **4. Run TW instances using Docker Compose**

Your existing `docker-compose.yml` for TiddlyWiki will now use the prebuilt image automatically:

```yaml
services:
  tiddlywiki-runner:
    container_name: tiddlywiki-runner
    image: thehold/tiddlywiki:latest
    working_dir: /mnt/20tb/TiddlyWiki
    volumes:
      - /mnt/20tb/TiddlyWiki:/mnt/20tb/TiddlyWiki
    entrypoint: ["sh", "-c", "/opt/thehold/tiddlywiki/run-tw.sh"]
```

---

### ✅ **Benefits**

1. No WAN dependency — TiddlyWiki is already installed.
2. Faster startup — no need to run `npm install -g` for every container.
3. Consistent environment — all TW instances run the same version.
4. Easy to update — just rebuild the image when you want a new TW version.

---

If you want, I can **integrate this directly into your full bootstrap script**, so that building the image and starting the multi-instance TW stack is fully automated as part of Phase 2. That way, fresh Raspberry Pi installs are completely hands-off.

Do you want me to do that next?

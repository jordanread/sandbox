Perfect — here’s a **ready-to-use Admiral Quick-Start Guide** in Markdown that you can drop into a file or render as a PDF. I’ve included placeholders for QR codes and prefilled URLs.

---

# 🏴‍☠️ Flomads Admiral Quick-Start Guide

> Minimal setup. Everything auto-syncs. Offline-first friendly.

---

## **1️⃣ Docs Folder (Syncthing)**

**Purpose:** Shared documents, spreadsheets, or PDFs.

### **On Android**

1. Install **Syncthing** from [F-Droid](https://f-droid.org/en/packages/com.nutomic.syncthingandroid/).
2. Open Syncthing → Tap **Add Device** → Scan QR code below:

```
[PI Syncthing Device QR Code Here]
```

3. Add shared folders:

   * **Docs Folder:** `/Syncthing/Docs`
   * **Notes Folder:** `/Syncthing/Notes`
4. Turn on **Send & Receive**.
5. Done! Any file added here will appear on the Pi automatically.

---

## **2️⃣ Notes & Lists (Joplin)**

**Purpose:** Grocery lists, reminders, shared notebooks.

### **On Android**

1. Install **Joplin** from [F-Droid](https://f-droid.org/en/packages/net.cozic.joplin/).
2. Open Joplin → Settings → Synchronization.
3. **Sync Target:** Joplin Server
   **URL:** `http://hold.flomads.com:22300`
   **(Replace with local IP if needed: `http://<pi-ip>:22300`)`
4. Tap **Sync** at top-right to confirm.
5. Create notebooks (e.g., **Grocery**, **Notes for the Admiral**) and start adding notes.

---

## **3️⃣ Shared Lists & Whiteboard**

* Use **Joplin notebooks** for collaborative lists and quick notes.
* Offline-safe: changes made while away sync automatically once the device reconnects.
* Great for silly notes, reminders, or grocery lists.

---

## **4️⃣ Photos (Optional / Low Priority)**

* Shared photos can be added to **Syncthing → Photos folder**.
* Will sync automatically with the Pi backend.
* Low priority, optional.

---

## **5️⃣ Troubleshooting**

* Ensure the phone is on the same LAN as the Pi, or Tailscale VPN is connected.
* Syncthing: Tap **Refresh** if something doesn’t appear.
* Joplin: Tap **Sync** to push/pull changes.

---

## **6️⃣ Notes for the Admiral**

* Nothing else to configure — just install, scan QR code, add folders, and go.
* Everything works offline-first; Pi handles syncing automatically.
* Updates are seamless — new devices just scan QR code.

---

If you want, I can **generate the exact PDF with embedded QR codes** that the setup script will create automatically for the Admiral, so you just hand her the PDF, and she’s ready to go.

Do you want me to do that next?

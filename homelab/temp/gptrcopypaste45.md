Perfect — we can expand the dashboard to include a **Syncthing + Obsidian section** with links, instructions, and a collapsible panel for offline-first LAN sync methodology. This keeps it visually clean but informative. Here’s the updated snippet you can add to the existing `generate-dashboard.sh` dashboard generator:

---

```bash
# ----------------------
# Syncthing + Obsidian Section
# ----------------------
cat <<EOF >> "$DASHBOARD_HTML"
<div class="section">
  <h2>Syncthing & Obsidian</h2>

  <!-- Syncthing GUI cards -->
EOF

# Detect running syncthing containers
docker ps --format '{{.Names}}' | grep syncthing- | while read -r CONTAINER; do
    echo "  <div class=\"card\"><a href=\"http://127.0.0.1:8384\" target=\"_blank\">$CONTAINER GUI</a></div>" >> "$DASHBOARD_HTML"
done

cat <<'EOF' >> "$DASHBOARD_HTML"

  <!-- Obsidian APK -->
  <div class="card">
    <a href="https://obsidian.md/download" target="_blank">Obsidian (APK / Desktop)</a>
  </div>

  <!-- Collapsible instructions -->
  <details class="card">
    <summary>Offline-first LAN sync instructions</summary>
    <ol style="margin-top:0.5em;">
      <li>Install Syncthing on all devices you want to sync Obsidian vaults with.</li>
      <li>Create a dedicated Obsidian vault folder (e.g., /mnt/20tb/Obsidian) and add it to Syncthing.</li>
      <li>On LAN devices, enable “Local Discovery” to allow peer-to-peer syncing without internet.</li>
      <li>Verify devices are connected and syncing by checking Syncthing GUIs.</li>
      <li>Optional: Configure folders with “Ignore Patterns” to exclude temporary or backup files.</li>
      <li>For mobile (APK) devices, scan the folder ID QR code from the desktop Syncthing instance.</li>
      <li>Obsidian can now work offline; changes will sync automatically when devices are online on LAN.</li>
    </ol>
  </details>
</div>
EOF
```

---

### **Enhancements:**

1. **Syncthing GUI cards** dynamically appear for all running containers (`syncthing-*`).
2. **Obsidian download link** included (desktop & mobile).
3. **Collapsible instructions** keep dashboard clean but allow users to read full setup guidance.
4. Designed to integrate with your **offline-first LAN sync methodology**: local discovery, peer-to-peer syncing, and ignoring temp files.

---

If you like, I can **integrate this fully into the existing dashboard generator**, so the script produces the complete `index.html` in one go with this section already included — meaning you’d only run **one script** and get the full dashboard including Syncthing + Obsidian instructions.

Do you want me to do that next?

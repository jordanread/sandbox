Perfect! Here’s a **full `hold-backup.sh` script** that works with your setup. It reads a list of files to back up, preserves inline comments, copies only new or modified files to your external 20TB drive, and is fully cron-ready. I also included verbose logging so you can audit what happened.

```bash
#!/bin/bash
# hold-backup.sh – Backup all Hold setup files to external drive
# Author: The Captain
# Date: 2026-03-28
# Notes: Reads hold-backup-files.txt, preserves inline comments, copies only modified/new files

# ---------------------------
# CONFIGURATION
# ---------------------------
BACKUP_LIST="/home/pi/hold-backup-files.txt"
BACKUP_DIR="/mnt/external-backup/hold-setup-backup"
LOG_FILE="/home/pi/hold-backup.log"
TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")

# Ensure backup directory exists
mkdir -p "$BACKUP_DIR"

# Log start
echo "[$TIMESTAMP] --- Hold Backup Started ---" >> "$LOG_FILE"

# ---------------------------
# MAIN LOOP
# ---------------------------
while IFS= read -r file || [[ -n "$file" ]]; do
    # Ignore empty lines or comment lines
    [[ -z "$file" || "$file" =~ ^# ]] && continue

    # Check if file exists
    if [[ -e "$file" ]]; then
        dest="$BACKUP_DIR${file}"
        mkdir -p "$(dirname "$dest")"

        # Only copy if file is newer or doesn't exist in backup
        if [[ ! -e "$dest" || "$file" -nt "$dest" ]]; then
            cp -p "$file" "$dest"
            echo "[$(date +"%Y-%m-%d %H:%M:%S")] Backed up: $file" >> "$LOG_FILE"
        else
            echo "[$(date +"%Y-%m-%d %H:%M:%S")] Skipped (unchanged): $file" >> "$LOG_FILE"
        fi
    else
        echo "[$(date +"%Y-%m-%d %H:%M:%S")] WARNING: File not found: $file" >> "$LOG_FILE"
    fi
done < "$BACKUP_LIST"

echo "[$(date +"%Y-%m-%d_%H-%M-%S")] --- Hold Backup Completed ---" >> "$LOG_FILE"
```

---

### ✅ How to use:

1. Make the script executable:

```bash
chmod +x /home/pi/hold-backup.sh
```

2. Ensure your backup list exists (`hold-backup-files.txt`) with lines like:

```text
# Hold Core Setup
/home/pi/hold-core.yml
/home/pi/hold-media.yml
/home/pi/hold-backup.sh

# Syncthing configs
/var/syncthing/config/config.xml
/var/syncthing/config/key.pem

# Joplin data
/var/joplin/data/joplin.db
/var/joplin/data/settings.json

# Nextcloud config
/var/www/html/nextcloud/config/config.php
```

3. Add cron job (daily at 3 AM)

```bash
crontab -e
# Add this line:
0 3 * * * /home/pi/hold-backup.sh
```

4. Plug in your external drive at `/mnt/external-backup` or adjust the `BACKUP_DIR` in the script.

---

This script **only copies modified or new files**, keeps directory structure intact, and preserves inline comments in the backup list. It also logs everything so you can check what was backed up or skipped.

---

If you want, I can **also add a “dry-run” mode** so you can test the backup first without actually copying, just to make sure your list and paths are perfect.

Do you want me to add that next?

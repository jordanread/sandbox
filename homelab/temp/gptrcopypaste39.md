Perfect — here’s a **cron-friendly backup script** for TheHold that reads your `/mnt/20tb/backup-list.txt` and archives everything to a timestamped `.tar.gz` on the same 20TB drive. It’s safe, incremental-friendly, and can be set to run daily or weekly via cron.

```bash
#!/usr/bin/env bash
# File: /mnt/20tb/thehold-backup.sh
# Purpose: Backup all TheHold data as listed in backup-list.txt
# Usage: ./thehold-backup.sh

set -euo pipefail

BACKUP_LIST="/mnt/20tb/backup-list.txt"
BACKUP_ROOT="/mnt/20tb/Backups"
DATE_STR=$(date +"%Y-%m-%d_%H-%M-%S")
BACKUP_DIR="$BACKUP_ROOT/$DATE_STR"

mkdir -p "$BACKUP_DIR"

echo "Starting TheHold backup at $(date)"
echo "Backup destination: $BACKUP_DIR"

if [[ ! -f "$BACKUP_LIST" ]]; then
    echo "ERROR: Backup list $BACKUP_LIST does not exist."
    exit 1
fi

while IFS= read -r SRC; do
    # Skip empty lines and comments
    [[ -z "$SRC" || "$SRC" =~ ^# ]] && continue
    if [[ -d "$SRC" ]]; then
        NAME=$(basename "$SRC")
        TAR_FILE="$BACKUP_DIR/${NAME}.tar.gz"
        echo "Archiving $SRC → $TAR_FILE"
        tar -czf "$TAR_FILE" -C "$(dirname "$SRC")" "$NAME"
    else
        echo "WARNING: Source $SRC does not exist, skipping."
    fi
done < "$BACKUP_LIST"

echo "Backup complete at $(date). All archives stored in $BACKUP_DIR"
```

---

### **Cron Setup**

1. Make the script executable:

```bash
chmod +x /mnt/20tb/thehold-backup.sh
```

2. Edit your crontab:

```bash
crontab -e
```

3. Example: daily backup at 3:00 AM:

```cron
0 3 * * * /mnt/20tb/thehold-backup.sh >> /mnt/20tb/backup.log 2>&1
```

This will create timestamped backups in `/mnt/20tb/Backups/` and log activity to `backup.log`.

---

If you like, I can also **modify the main `hold-setup.sh`** so it automatically installs this backup script and cron job during the interactive setup, fully automating Phase 9.

Do you want me to do that next?

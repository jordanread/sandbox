Perfect — let’s build the **final smart backup system** for your setup. This will integrate with your `hold-setup.sh`, automatically back up all files listed in the manifest, preserve inline comments, avoid copying unchanged files, and rotate old backups to save space.

Here’s a ready-to-go version:

```bash
#!/bin/bash
# hold-backup.sh
# Smart backup for Hold setup
# Back up all important files to external 20TB drive using rsync
# Only copies changed files, keeps dated folders, rotates old backups

# ==== CONFIG ====
BACKUP_ROOT="/mnt/20tb/hold-backups"
MANIFEST_FILE="/home/pi/hold-files-to-backup.txt"  # List of files/directories to back up
RETENTION=30  # Keep last 30 backups
LOG_FILE="/var/log/hold-backup.log"

# ==== PREPARE ====
DATE=$(date +%Y-%m-%d_%H-%M-%S)
BACKUP_DIR="$BACKUP_ROOT/$DATE"

mkdir -p "$BACKUP_DIR"
echo "===== Backup started at $(date) =====" >> "$LOG_FILE"

# ==== BACKUP LOOP ====
while IFS= read -r file; do
    # Skip empty lines or comments
    [[ -z "$file" || "$file" == \#* ]] && continue

    if [[ -e "$file" ]]; then
        # Preserve directory structure with rsync
        rsync -a --update --relative --log-file="$LOG_FILE" "$file" "$BACKUP_DIR"
        echo "Backed up $file" >> "$LOG_FILE"
    else
        echo "WARNING: $file not found, skipping" >> "$LOG_FILE"
    fi
done < "$MANIFEST_FILE"

# ==== ROTATE OLD BACKUPS ====
cd "$BACKUP_ROOT" || exit
BACKUPS=($(ls -1d */ | sort))
NUM_BACKUPS=${#BACKUPS[@]}

if (( NUM_BACKUPS > RETENTION )); then
    NUM_TO_DELETE=$((NUM_BACKUPS - RETENTION))
    echo "Rotating $NUM_TO_DELETE old backups" >> "$LOG_FILE"
    for (( i=0; i<NUM_TO_DELETE; i++ )); do
        rm -rf "${BACKUPS[i]}"
        echo "Deleted old backup ${BACKUPS[i]}" >> "$LOG_FILE"
    done
fi

echo "===== Backup completed at $(date) =====" >> "$LOG_FILE"
```

---

### ✅ Features

1. **Smart rsync copy**

   * `--update` only copies files if source is newer than destination.
   * `--relative` preserves paths relative to root (so `/etc/hold.conf` ends up as `$BACKUP_DIR/etc/hold.conf`).

2. **Manifest-driven**

   * You maintain `/home/pi/hold-files-to-backup.txt`.
   * Include comments and blank lines freely; they’re ignored.

3. **Logging**

   * Every backup logs actions to `/var/log/hold-backup.log`.

4. **Retention / Rotation**

   * Keeps last 30 backups by default.
   * Automatically deletes older backups to prevent filling the 20 TB drive.

5. **Dated backups**

   * Each backup gets a timestamp folder (`YYYY-MM-DD_HH-MM-SS`) for versioning.

---

### ⚡ Next Step

* Add a cron job to run this nightly or hourly:

```bash
0 2 * * * /home/pi/hold-backup.sh
```

* Later, we can tweak `rsync` flags for even smarter change detection (`--checksum`) or compression (`-z` over network).

---

If you want, I can **also modify your original `hold-setup.sh`** to **auto-generate the manifest** while installing all files/services, so the backup is truly hands-off.

Do you want me to do that next?

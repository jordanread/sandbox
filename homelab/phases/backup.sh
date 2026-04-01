setup_backup() {
    if [[ -f "$BASE_DIR/mount_point" ]]; then
        BASE_SHARE=$(cat "$BASE_DIR/mount_point")
    else
        echo "No mount point found. Skipping backup setup."
        return
    fi

    BACKUP_DIR="$BASE_SHARE/backups/thehold"
    BACKUP_SCRIPT="/usr/local/bin/hold-backup.sh"

    cat <<EOF >"$BACKUP_SCRIPT"
#!/usr/bin/env bash

BACKUP_DIR="$BACKUP_DIR"
MANIFEST_FILE="$MANIFEST"

mkdir -p "\$BACKUP_DIR"

while read -r FILE; do
    [[ "\$FILE" =~ ^#.*$ ]] && continue
    [[ ! -e "\$FILE" ]] && continue

    DEST="\$BACKUP_DIR\$FILE"
    mkdir -p "\$(dirname "\$DEST")"
    cp -au "\$FILE" "\$DEST"
done < "\$MANIFEST_FILE"

echo "Backup completed at \$(date)."
EOF

    chmod +x "$BACKUP_SCRIPT"

    echo "Backup script created: $BACKUP_SCRIPT"
}
setup_samba() {
    if ! confirm "Configure Samba shares?"; then
        return
    fi

    # Load mount point
    if [[ -f "$BASE_DIR/mount_point" ]]; then
        BASE_SHARE=$(cat "$BASE_DIR/mount_point")
    else
        read -r -p "Enter base directory to share [/mnt/storage]: " BASE_SHARE
        BASE_SHARE=${BASE_SHARE:-/mnt/storage}
    fi

    echo "Using base share: $BASE_SHARE"

    SMB_CONF="/etc/samba/smb.conf"

    # Ensure base permissions
    run_cmd chmod 755 "$BASE_SHARE"

    echo ""
    echo "Scanning directories in $BASE_SHARE..."
    mapfile -t dirs < <(find "$BASE_SHARE" -maxdepth 1 -mindepth 1 -type d)

    if [[ ${#dirs[@]} -eq 0 ]]; then
        echo "No directories found to share."
        return
    fi

    for dir in "${dirs[@]}"; do
        name=$(basename "$dir")

        if grep -q "\[$name\]" "$SMB_CONF"; then
            echo "Share [$name] already exists"
            continue
        fi

        echo ""
        echo "Directory: $dir"

        if confirm "Share this directory?"; then
            if confirm "Allow guest access?"; then
                GUEST="yes"
            else
                GUEST="no"
            fi

            run_cmd bash -c "cat >> $SMB_CONF" <<EOF

[$name]
   path = $dir
   browseable = yes
   read only = no
   guest ok = $GUEST
   create mask = 0664
   directory mask = 0775
EOF

            log_manifest "Samba share: $name -> $dir"
        fi
    done

    if confirm "Set Samba password for $USER_NAME?"; then
        smbpasswd -a "$USER_NAME"
    fi

    run_cmd systemctl restart smbd

    echo "Samba setup complete"
}
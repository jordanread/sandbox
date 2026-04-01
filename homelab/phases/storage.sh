select_device_uuid() {
    local var_name="$1"
    local prompt="$2"

    echo ""
    echo "Available devices:"
    lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT,UUID

    echo ""

    mapfile -t lines < <(lsblk -n -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT,UUID -P)

    local options=()
    local uuids=()

    for line in "${lines[@]}"; do
        eval "$line"

        # Skip entries without UUID
        [[ -z "${UUID:-}" ]] && continue
        # Skip swap entries
        [[ "$FSTYPE" == "swap" ]] && continue
        # Skip zram entries
        [[ "$NAME" == zram* ]] && continue
        # Skip system partitions
        if [[ "$MOUNTPOINT" == "/" || "$MOUNTPOINT" == "/boot/firmware" ]]; then
            continue
        fi

        display="$NAME $SIZE $FSTYPE ${LABEL:-no-label} ${MOUNTPOINT:-unmounted}"

        options+=("$display")
        uuids+=("$UUID")
    done

    PS3="$prompt "
    select choice in "${options[@]}"; do
        if [[ -n "$choice" ]]; then
            local index=$((REPLY - 1))
            declare -g "$var_name=${uuids[$index]}"
            echo "Selected UUID: ${!var_name}"
            break
        fi
    done
}

get_device_label() {
    blkid -o value -s LABEL UUID="$1" 2>/dev/null || true
}

setup_storage() {
    select_device_uuid SELECTED_UUID "Select a device:"
    echo "DEBUG UUID: $SELECTED_UUID"
    if [[ -z "${SELECTED_UUID:-}" ]]; then
        echo "No UUID selected"
        return
    fi

    # Detect filesystem type
    if ! FS_TYPE=$(blkid -o value -s TYPE UUID="$SELECTED_UUID"); then
        echo "Error: Could not determine filesystem type for UUID $SELECTED_UUID"
        return
    fi  
    LABEL=$(get_device_label "$SELECTED_UUID")

    echo "Detected filesystem: $FS_TYPE"
    echo "Detected label: ${LABEL:-<none>}"

    # Default mount name = label OR fallback
    DEFAULT_NAME="${LABEL:-storage}"

    read -r -p "Enter mount name [$DEFAULT_NAME]: " MOUNT_NAME
    MOUNT_NAME=${MOUNT_NAME:-$DEFAULT_NAME}

    MOUNT_POINT="/mnt/$MOUNT_NAME"

    echo "Mount point will be: $MOUNT_POINT"

    run_cmd mkdir -p "$MOUNT_POINT"

    # Build fstab entry based on filesystem
    if [[ "$FS_TYPE" == "ext4" ]]; then
        FSTAB_ENTRY="UUID=$SELECTED_UUID $MOUNT_POINT ext4 defaults,nofail 0 2"
    else
        # ntfs / exfat
        uid=$(id -u "$USER_NAME")
        gid=$(id -g "$USER_NAME")
        FSTAB_ENTRY="UUID=$SELECTED_UUID $MOUNT_POINT $FS_TYPE defaults,nofail,uid=$uid,gid=$gid,umask=022 0 2"
    fi

    echo "Proposed fstab entry:"
    echo "$FSTAB_ENTRY"

    if confirm "Add this to /etc/fstab?"; then
        if ! grep -q "UUID=$SELECTED_UUID" /etc/fstab; then
            run_cmd bash -c "printf '%s\n' '$FSTAB_ENTRY' >> /etc/fstab"
        else
            echo "Entry already exists in fstab"
        fi
    fi

    # Mount it
    if confirm "Mount now?"; then
        if [[ -d "$MOUNT_POINT" && -n "$(ls -A "$MOUNT_POINT" 2>/dev/null)" ]]; then
            echo "WARNING: $MOUNT_POINT is not empty."
            echo "Mounting will hide existing files."
            confirm "Continue anyway?" || return
        fi
        run_cmd mount -a
    fi

    # Fix permissions
    run_cmd chmod 755 "$MOUNT_POINT"
    #For persistence so samba knows
    echo "$MOUNT_POINT" > "$BASE_DIR/mount_point"
    echo "Storage setup complete at $MOUNT_POINT"

    echo ""
    echo "Mounted filesystems:"
    run_cmd df -h | grep "$MOUNT_POINT" || true
}
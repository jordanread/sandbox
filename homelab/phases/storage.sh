#!/usr/bin/env bash

setup_storage() {
    echo
    echo "Available devices:"

    # Collect device info using lsblk
    mapfile -t RAW_DEVICES < <(lsblk -no NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT,UUID,TYPE -P)

    DEVICES=()

    index=1

    for line in "${RAW_DEVICES[@]}"; do
        eval "$line"

        # Skip invalid entries
        if [[ "$MOUNTPOINT" == "/" || "$MOUNTPOINT" == "/boot/firmware" ]]; then
            continue
        fi
        [[ -z "$UUID" ]] && continue
        [[ "$FSTYPE" == "swap" ]] && continue
        [[ "$NAME" == zram* ]] && continue
        [[ "$NAME" == loop* ]] && continue

        # Only show partitions (skip whole disks with no fs)
        [[ -z "$FSTYPE" ]] && continue

        DEVICES+=("$NAME|$SIZE|$FSTYPE|$LABEL|$MOUNTPOINT|$UUID")

        printf "%d) %s %s %s %s %s\n" \
            "$index" "$NAME" "$SIZE" "$FSTYPE" "${LABEL:-no-label}" "${MOUNTPOINT:-unmounted}"

        ((index++))
    done

    if [[ ${#DEVICES[@]} -eq 0 ]]; then
        echo "No usable storage devices found."
        return 1
    fi

    echo
    read -rp "Select a device: " choice

    if ! [[ "$choice" =~ ^[0-9]+$ ]] || (( choice < 1 || choice > ${#DEVICES[@]} )); then
        echo "Invalid selection."
        return 1
    fi

    SELECTED="${DEVICES[$((choice-1))]}"

    IFS="|" read -r NAME SIZE FSTYPE LABEL MOUNTPOINT UUID <<< "$SELECTED"

    echo
    echo "Selected device:"
    echo "  NAME: $NAME"
    echo "  SIZE: $SIZE"
    echo "  FSTYPE: $FSTYPE"
    echo "  LABEL: ${LABEL:-<none>}"
    echo "  UUID: $UUID"

    # Determine mount point
    if [[ -n "$LABEL" ]]; then
        MOUNT_NAME="$LABEL"
    else
        MOUNT_NAME="disk-$UUID"
    fi


    read -r -p "Enter mount name [/mnt/$MOUNT_NAME]: " mntName
    MOUNT_NAME=${mntName:-$MOUNT_NAME}

    MOUNT_POINT="/mnt/$MOUNT_NAME"

    echo "Mount point will be: $MOUNT_POINT"

    # Debug block (super useful)
    echo
    echo "DEBUG:"
    echo "  SELECTED_DEVICE $NAME"
    echo "  SELECTED_UUID $UUID"
    echo "  SELECTED_FSTYPE $FSTYPE"
    echo "  SELECTED_LABEL $LABEL"
    echo "  SELECTED_MOUNT $MOUNT_POINT"

    # Persist state (this is the big win)
    set_state STORAGE_DEVICE "$NAME"
    set_state STORAGE_UUID "$UUID"
    set_state STORAGE_FSTYPE "$FSTYPE"
    set_state STORAGE_LABEL "$LABEL"
    set_state STORAGE_MOUNT "$MOUNT_POINT"

    # Mount directory
    run_cmd mkdir -p "$MOUNT_POINT"

    # Add to fstab if not already present
    if ! grep -q "$UUID" /etc/fstab 2>/dev/null; then

        # Build fstab entry based on filesystem
        if [[ "$FSTYPE" == "ext4" ]]; then
            FSTAB_ENTRY="UUID=$UUID $MOUNT_POINT ext4 defaults,nofail 0 2"
        else
            # ntfs / exfat
            uid=$(id -u "$USER_NAME")
            gid=$(id -g "$USER_NAME")
            FSTAB_ENTRY="UUID=$UUID $MOUNT_POINT $FSTYPE defaults,nofail,uid=$uid,gid=$gid,umask=022 0 2"
        fi

        if [[ "$DRY_RUN" == true ]]; then
            echo "----- [DRY RUN] Would append to /etc/fstab -----"
            echo "$FSTAB_ENTRY"
            echo "-----------------------------------------------"
        else
            echo "$FSTAB_ENTRY" | sudo tee -a /etc/fstab > /dev/null
        fi
    else
        echo "fstab entry already exists for UUID $UUID"
    fi

    # Mount it
    run_cmd sudo mount -a

    echo
    echo "Storage setup complete."
}
#!/usr/bin/env bash

setup_storage() {
    local app_storage_help
    app_storage_help="I'm a helper!!"
    if confirm "Do you have an external drive to use for app storage?"; then
        setup_external_storage
    fi
    setup_app_storage
    #echo $app_storage_help
   
}

setup_external_storage() {
    install_storage_packages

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


    read -r -p "Enter mount name if you want to change it [/mnt/$MOUNT_NAME]: " mntName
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
    run_cmd mount -a

    echo
    echo "Storage setup complete."

}

setup_app_storage() {
    echo "I haven't done this yet, but really, I just need to create a path selector, just going to default for now. Run through this happy path first, and then work on my use case, of using an external drive with existing directories."
    echo "‼️ NOT IMPLEMENTED YET - DEFAULTING TO $BASE_DIR/appstorage/ ‼️"
    
    confirm_current BASE_DIR

    set_state APP_STORAGE_DIR "$BASE_DIR/appstorage"

    echo "$BASE_DIR"
    # echo "Exiting..."
    # exit 1
}

# ---------------------------------------
# Required Packages
# ---------------------------------------
install_storage_packages() {
    # THIS WAS TESTED ON A FRESH RASPBERRY PI OS LITE INSTALL, SO IT HASN'T BEEN CONFIRMED ON OTHER MINIMALIST INSTALLS, BUT I KNOW I USE IT, SO MIGHT AS WELL CHECK - FOR LSBLK
    install_pkg util-linux
}
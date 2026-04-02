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

    confirm_current MOUNT_NAME "a mount name"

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


    # Add to fstab if not already present
    if ! grep -q "$UUID" /etc/fstab 2>/dev/null; then

        # Build fstab entry based on filesystem
        if [[ "$FSTYPE" == "ext4" ]]; then
            FSTAB_ENTRY="UUID=$UUID $MOUNT_POINT ext4 defaults,nofail 0 2"
        else
            # TODO: Test
            # ntfs / exfat
            uid=$(id -u "$REAL_USER")
            gid=$(id -g "$REAL_USER")
            FSTAB_ENTRY="UUID=$UUID $MOUNT_POINT $FSTYPE defaults,nofail,uid=$uid,gid=$gid,umask=022 0 2"
        fi

        if [[ "$DRY_RUN" == true ]]; then
            echo "----- [DRY RUN] Would append to /etc/fstab -----"
            echo "$FSTAB_ENTRY"
            echo "-----------------------------------------------"
        else
            echo "$FSTAB_ENTRY" | sudo tee -a /etc/fstab > /dev/null    
            # Mount directory
            run_cmd --root mkdir -p "$MOUNT_POINT"
            # I THINK I NEED TO CHMOD HERE OR AFTER MOUNTING
            # Mount it
            run_cmd --root mount "$MOUNT_POINT"
        fi
    else
        EXISTING_MOUNT=$(grep "$UUID" /etc/fstab 2>/dev/null | awk '{print $2}')
        echo "fstab entry already exists for UUID $UUID and has a mount point of $EXISTING_MOUNT"
        echo "Please delete the following line from /etc/fstab if you know what you are doing, and restart the script"
        echo $(grep "$UUID" /etc/fstab 2>/dev/null)
        echo "Exiting..."
        exit 1
    fi



    echo
    echo "Storage setup complete."

}

setup_app_storage() {    
    APP_STORAGE_DIR="${MOUNT_POINT:-$BASE_DIR}/$HOMELAB_NAME-app-data"
    confirm_current APP_STORAGE_DIR "application data directory" 
    set_state APP_STORAGE_DIR "$APP_STORAGE_DIR"
}

# ---------------------------------------
# Required Packages
# ---------------------------------------
install_storage_packages() {
    # THIS WAS TESTED ON A FRESH RASPBERRY PI OS LITE INSTALL, SO IT HASN'T BEEN CONFIRMED ON OTHER MINIMALIST INSTALLS, BUT I KNOW I USE IT, SO MIGHT AS WELL CHECK - FOR LSBLK
    install_pkg util-linux
}
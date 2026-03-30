#!/usr/bin/env bash
set -e

echo "======================================="
echo "   Jordan's homelab auto setup"
echo "======================================="

USER_NAME=$(whoami)
HOST_NAME=$(hostname)
THEHOLD_ROOT="/opt/thehold"
TW_ROOT="/mnt/20tb/TiddlyWiki"
BASE_DIR="/opt/$HOST_NAME"
BACKUP_ROOT="/mnt/20tb/Backups/thehold"
MANIFEST="$BASE_DIR/manifest.txt"
DRY_RUN=true

# ---------------------------------------
# 0. Helper functions
# ---------------------------------------
confirm() {
    read -p "$1 [Y/n]: " response
    response=${response:-y}  # Default to 'y' if empty
    if [[ "$response" =~ ^[Yy]$ ]]; then
        echo "You confirmed yes"
    else
        echo "You confirmed no"
    fi
    [[ "$response" =~ ^[Yy]$ ]]
}

prompt_continue() {
  read -p "Do you want to continue? [Y/n]: " response
  if [[ "$response" =~ ^[Nn]$ ]]; then
    echo "Stopping setup."
    exit 0
  fi
}

select_option() {
    local var_name="$1"
    local prompt="$2"
    shift 2  # Remove first two arguments
    local options=("$@")  # All remaining arguments are options
    
    PS3="$prompt "
    select choice in "${options[@]}"; do
        if [[ -n "$choice" ]]; then
            declare -g "$var_name=$choice"  # Assign to the specified global variable
            echo "You selected: $choice"
            break
        else
            echo "Invalid selection. Please try again."
        fi
    done
}

select_device_uuid() {
    local var_name="$1"
    local prompt="$2"
    
    # Get lsblk output and parse into array
    local -a devices
    local -a uuids
    
    while IFS= read -r line; do
        # Skip header and empty lines
        [[ -z "$line" || "$line" =~ ^NAME ]] && continue
        
        # Extract device name and UUID
        local name=$(echo "$line" | awk '{print $1}')
        local uuid=$(echo "$line" | awk '{print $4}')
        
        devices+=("$name - $uuid")
        uuids+=("$uuid")
    done < <(lsblk -f)
    
    PS3="$prompt "
    select choice in "${devices[@]}"; do
        if [[ -n "$choice" ]]; then
            # Find the index of the selected device
            local index=$((REPLY - 1))
            declare -g "$var_name=${uuids[$index]}"
            echo "You selected UUID: ${!var_name}"
            break
        else
            echo "Invalid selection. Please try again."
        fi
    done
}

run_cmd() {
    if [[ "$DRY_RUN" == true ]]; then
        echo "[DRY RUN] $*"
    else
        "$@"
    fi
}

if [[ "$1" == "--apply" ]]; then
    DRY_RUN=false
fi

echo $DRY_RUN
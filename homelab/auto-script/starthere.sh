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
        echo "[DRY RUN] $@"
    else
        "$@"
    fi
}

# ---------------------------------------
# 0.5 Arguments
# ---------------------------------------
if [[ "$1" == "--apply" ]]; then
    DRY_RUN=false
fi
# ---------------------------------------
# 1. Install Base Packages & Upgrade
# ---------------------------------------


echo "Welcome to Jordan's Homelab Script!"
echo "Let's take a look at the configuration (if these aren't correct, stop running this and edit the script.)"
echo "********************************"
echo "Right now the user is $USER_NAME."
echo "The host name is $HOST_NAME. This is used for the on-machine directory containing all the configuration files."
echo "This means that the base directory for configuration will be $BASE_DIR."
echo "You don't need to remember this, since we will automatically create a manifest for items to backup."

echo "Ready to upgrade packages, and install base homelab packages..."
echo "curl wget git vim htop ufw lsb-release ca-certificates gnupg samba git"
prompt_continue
run_cmd sudo apt update && sudo apt full-upgrade -y
# run_cmd sudo apt install -y \
#   curl wget git vim htop ufw lsb-release \
#   ca-certificates gnupg samba git

if confirm "Do you have an external drive you want to automount?"; then
    select_device_uuid
fi

exit 0
# ---------------------------------------
# 6. Firewall
# ---------------------------------------
echo ""
echo "Configuring firewall..."
sudo ufw allow ssh
sudo ufw allow 80/tcp
sudo ufw allow 53
sudo ufw allow 445/tcp
sudo ufw allow 137:138/udp
sudo ufw --force enable
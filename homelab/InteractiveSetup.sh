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
    local response
    read -p "$1 [Y/n]: " response
    response=${response:-y}
    [[ "$response" =~ ^[Yy]$ ]]
}

prompt_continue() {
    if ! confirm "Do you want to continue?"; then
        echo "Stopping setup."
        exit 0
    fi
}

select_option() {
    local var_name="$1"
    local prompt="$2"
    shift 2
    local options=("$@")
    
    if [[ ${#options[@]} -eq 0 ]]; then
        echo "Error: select_option requires at least one option" >&2
        return 1
    fi
    
    PS3="$prompt "
    select choice in "${options[@]}"; do
        if [[ -n "$choice" ]]; then
            declare -g "$var_name=$choice"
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
    
    local -a devices
    local -a uuids
    
    # Use the wrapper
    while IFS='|' read -r name uuid; do
        devices+=("$name - $uuid")
        uuids+=("$uuid")
    done < <(run_with_jq lsblk -f --json | jq -r '.blockdevices[] | "\(.name)|\(.uuid // "N/A")"')
    
    PS3="$prompt "
    select choice in "${devices[@]}"; do
        if [[ -n "$choice" ]]; then
            local index=$((REPLY - 1))
            declare -g "$var_name=${uuids[$index]}"
            echo "You selected UUID: ${!var_name}"
            break
        else
            echo "Invalid selection. Please try again."
        fi
    done
}

run_with_jq() {
    local jq_was_installed=false
    local result
    
    # Check if jq is installed
    if command -v jq &> /dev/null; then
        jq_was_installed=true
    else
        echo "jq not found. Installing... (this ignores the dry-run, and actually installs and uninstalls it. Mostly for testing)"
        #run_cmd sudo apt install -y jq
        sudo apt install -y jq
    fi
    
    # Run the command passed as argument
    result=$("$@")
    
    # If we installed jq, clean it up
    if [[ "$jq_was_installed" == false ]]; then
        echo "Cleaning up jq..."
        # run_cmd sudo apt remove -y jq
        # run_cmd sudo apt autoremove -y
        sudo apt remove -y jq
        sudo apt autoremove -y
    fi
    
    # Return the result
    echo "$result"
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
echo ""
prompt_continue
run_cmd sudo apt update 
run_cmd sudo apt full-upgrade -y
run_cmd sudo apt install -y \
  curl wget git vim htop ufw lsb-release \
  ca-certificates gnupg samba git

if confirm "Do you have an external drive you want to automount?"; then
    # lsblk -f
    # echo "----------------------------------------------"
    select_device_uuid
fi



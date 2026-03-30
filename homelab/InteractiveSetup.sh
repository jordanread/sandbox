#!/usr/bin/env bash
set -euo pipefail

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
    
    local jq_was_installed=false
    local -a devices
    local -a uuids
    
    # Check if jq is installed
    if command -v jq &> /dev/null; then
        jq_was_installed=true
    else
        echo "jq not found. Installing..."
        sudo apt update
        sudo apt install -y jq

        # run_cmd sudo apt update
        # run_cmd sudo apt install -y jq
    fi
    
    # Parse lsblk output
    while IFS='|' read -r name uuid; do
        devices+=("$name - $uuid")
        uuids+=("$uuid")
    done < <(lsblk -f --json | jq -r '.blockdevices[] | "\(.name)|\(.uuid // "N/A")"')
    
    # Clean up jq if we installed it
    if [[ "$jq_was_installed" == false ]]; then
        # echo "Cleaning up jq..."
        # run_cmd sudo apt remove -y jq
        # run_cmd sudo apt autoremove -y

        sudo apt remove -y jq
        sudo apt autoremove -y
    fi
    
    # Selection menu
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

#Ensure for samba shares that the mount point has execute permissions 0755 instead of what I experienced, 0700

#TODO: setup samba shares based on local shares if no external harddrive is selected and automounted
# Go through root directories on external drive and determine if they should be shared, and with what permissions.
# If external hard drive is added to fstab, ensure that a samba admin share is created with credentials for read/write access.


# Figure out if docker containers are going to be used. If so, build a local portainer container, and add to backup manifest.
# Identify what needs to be shared and how. 
# Configure separate stack that only starts if external hard drive is connected (if selected)
# Core systems works as a name, figure out a better name for external ones than just media. It's more than that and the name should reflect.
# Install Caddy? Using external dns resolution? Using internal dns resolution? PiHole is no longer required for me, but maybe a setup for other folks. That gets tricky with the router they are using. Maybe stub out pihole install with generic instructions and a super obvious message that this may not work right. 
# Figure out the best way to workflow potentialities. Without docker, they can set it up themselves. With docker (assuming external drive, but maybe not), let's figure out how and where to install Tiddlywiki multi-site directories, a gitlab (or something like that) hoster for bare repositories to clone from (maybe with github integration?), a calibre-web container for ebooks, an audiobookshelf container for audiobooks/podcasts. 
# Create the same interactive prompts for syncthing, joplin, immich, etc
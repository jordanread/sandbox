# ---------------------------------------
# Helpers
# ---------------------------------------
base_config() {
    echo "User: $USER_NAME"
    echo "Host: $HOST_NAME"

    if ! confirm "Assuming a homelab name of $HOST_NAME. Keep it?"; then
        read -r -p "Enter new homelab name [$HOMELAB_NAME]: " homelabname
        HOMELAB_NAME=${homelabname:-$HOMELAB_NAME}       
    fi

    BASE_DIR="/opt/$HOMELAB_NAME" # DEFAULT

    if ! confirm "Using $BASE_DIR for on-device (mission critical) data storage. Keep it?"; then
        read -r -p "Enter new base directory name [$BASE_DIR]: " dirname
        BASE_DIR=${homelabname:-$HOMELAB_NAME}    
    fi

    # NOW WE CAN START SAVING STATE

    STATE_FILE="$BASE_DIR/state.env"
    MANIFEST="$BASE_DIR/manifest.txt"

    init_state


    echo "Homelab name: $HOMELAB_NAME"
    echo "Base Dir: $BASE_DIR"
    set_state HOMELAB_NAME "$HOMELAB_NAME"
    set_state BASE_DIR "$BASE_DIR"

    run_cmd mkdir -p "$BASE_DIR"
    run_cmd touch "$MANIFEST"
    echo "Manifest: $MANIFEST"

    
}

select_services() {
    # 1. Define the options: "Tag" "Description" "Initial State"
    local options=(
        "CNF_STORAGE" "Configure storage options" ON
        "CNF_SAMBA" "Configure samba shares"     ON
        "CNF_CADDY" "Configure caddy"    ON
        "CNF_DOCKER" "Setup docker (automatically configures caddy)" ON
        "CNF_PIHOLE" "Setup pihole"     OFF
    )

    # 2. Run whiptail checklist
    # Syntax: whiptail --checklist <text> <height> <width> <list-height> [tag item status]...
    choices=$(whiptail --title "System Configuration" \
        --checklist "Use [Space] to select/deselect and [Enter] to confirm:" \
        15 60 5 \
        "${options[@]}" \
        3>&1 1>&2 2>&3)

    # Check if user cancelled (Exit status 0 is Success)
    exit_status=$?
    if [ $exit_status -ne 0 ]; then
        echo "User cancelled or escaped."
        echo "Exiting..."
        return 1
    fi

    # 3. Assign variables based on selections
    # We initialize variables as 'false' or empty
    CNF_STORAGE=false
    CNF_SAMBA=false
    CNF_CADDY=false
    CNF_DOCKER=false
    CNF_PIHOLE=false

    # Parse the output (it comes back as "OPT_A" "OPT_C")
    for choice in $choices; do
        case $choice in
            "\"CNF_STORAGE\"") CNF_STORAGE=true ;;
            "\"CNF_SAMBA\"") CNF_SAMBA=true ;;
            "\"CNF_CADDY\"") CNF_CADDY=true ;;
            "\"CNF_PIHOLE\"") CNF_PIHOLE=true ;;
        esac
    done

    # 4. Confirmation step
    echo -e "\n--- Selection Summary ---"
    echo "Storage: $CNF_STORAGE"
    echo "Samba:  $CNF_SAMBA"
    echo "Caddy: $CNF_CADDY"
    echo "Docker: $CNF_DOCKER"
    echo "PiHole: $CNF_PIHOLE"
}

run_cmd() {
    if [[ "$DRY_RUN" == true ]]; then
        echo "[DRY RUN] $*"
    else
        "$@"
    fi
}

confirm() {
    local response
    read -r -p "$1 [Y/n]: " response
    response=${response:-y}
    [[ "$response" =~ ^[Yy]$ ]]
}

confirm_current() {
    # $1 is the name of the variable we want to potentially update
    # $2 is the prompt label (optional, defaults to "value")
    echo "$1"
    local -n var_ref=$1
    local prompt_label=${2:-"value"}
    local user_input

    read -r -p "Enter $prompt_label if you want to change it [$var_ref]: " user_input
    
    # If user_input is not empty, update the original variable
    var_ref=${user_input:-$var_ref}
}

log_manifest() {
    mkdir -p "$BASE_DIR"
    echo "$1" >> "$MANIFEST"
}

install_pkg() {
    if ! dpkg -s "$1" &>/dev/null; then
        run_cmd apt install -y "$1"
        log_manifest "Installed package: $1"
    else
        echo "$1 already installed"
    fi
}

run_phase() {
    local name="$1"
    shift
    echo ""
    echo "===== $name ====="
    if confirm "Run $name?"; then
        "$@"
    else
        echo "Skipping $name"
    fi
}

init_state() {
    mkdir -p "$BASE_DIR"
    touch "$STATE_FILE"
}

set_state() {
    local key="$1"
    local value="$2"

    # overwrite existing key if present
    if grep -q "^${key}=" "$STATE_FILE"; then
        sed -i "s|^${key}=.*|${key}=\"${value}\"|" "$STATE_FILE"
    else
        echo "${key}=\"${value}\"" >> "$STATE_FILE"
    fi
}

get_state() {
    local key="$1"
    grep "^${key}=" "$STATE_FILE" | cut -d= -f2- | tr -d '"'
}

append_template() {
    local template="$1"
    local target="$2"

    TMP_FILE=$(mktemp)
    cp "$template" "$TMP_FILE"

    # apply replacements
    sed -i "s|__CORE_ROOT__|$CORE_ROOT|g" "$TMP_FILE"

    run_cmd bash -c "cat '$TMP_FILE' >> '$target'"
    rm -f "$TMP_FILE"
}
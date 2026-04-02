base_config() {
    echo "User: $USER_NAME"
    echo "Host: $HOST_NAME"
    echo "Real User: $REAL_USER"

    confirm_current HOMELAB_NAME "a homelab name"

    BASE_DIR="/opt/$HOMELAB_NAME" # DEFAULT
    confirm_current BASE_DIR "mission critical storage location"

    # NOW WE CAN START SAVING STATE

    STATE_FILE="$BASE_DIR/state.env"
    MANIFEST="$BASE_DIR/manifest.txt"

    init_state


    echo "Homelab name: $HOMELAB_NAME"
    echo "Base Dir: $BASE_DIR"

    set_state USER_NAME "$USER_NAME"
    set_state HOST_NAME "$HOST_NAME"
    set_state REAL_USER "$REAL_USER"
    set_state HOMELAB_NAME "$HOMELAB_NAME"
    set_state BASE_DIR "$BASE_DIR"

    run_cmd --root mkdir -p "$BASE_DIR"
    run_cmd --root touch "$MANIFEST"
    echo "Manifest: $MANIFEST"

    
}

select_services() {
    # 1. Define the options: "Tag" "Description" "Initial State"
    local options=(
        "STORAGE" "Configure storage options" ON
        "SAMBA" "Configure samba shares"     ON
        "CADDY" "Configure caddy"    ON
        "DOCKER" "Setup docker" ON
        "PIHOLE" "Setup pihole"     OFF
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
    INSTALL_STORAGE=false
    INSTALL_SAMBA=false
    INSTALL_CADDY=false
    INSTALL_DOCKER=false
    INSTALL_PIHOLE=false

    # Parse the output (it comes back as "OPT_A" "OPT_C")
    for choice in $choices; do
        case $choice in
            "\"STORAGE\"") INSTALL_STORAGE=true ;;
            "\"SAMBA\"") INSTALL_SAMBA=true ;;
            "\"CADDY\"") INSTALL_CADDY=true ;;
            "\"DOCKER\"") INSTALL_DOCKER=true ;;
            "\"PIHOLE\"") INSTALL_PIHOLE=true ;;
        esac
    done

    # 4. Confirmation step
    echo -e "\n--- Selection Summary (DEBUG) ---"
    echo "Install & Configure Storage: $INSTALL_STORAGE"
    echo "Install & Configure Samba:  $INSTALL_SAMBA"
    echo "Install & Configure Caddy: $INSTALL_CADDY"
    echo "Install & Configure Docker: $INSTALL_DOCKER"
    echo "Install & Configure PiHole: $INSTALL_PIHOLE"

    set_state INSTALL_STORAGE $INSTALL_STORAGE
    set_state INSTALL_SAMBA $INSTALL_SAMBA
    set_state INSTALL_CADDY $INSTALL_CADDY
    set_state INSTALL_DOCKER $INSTALL_DOCKER
    set_state INSTALL_PIHOLE $INSTALL_PIHOLE
}

# ---------------------------------------
# Required Packages
# ---------------------------------------
install_base_packages() {
    run_cmd --root apt update || true
    run_cmd --root apt full-upgrade -y || true

    for pkg in curl wget htop ufw lsb-release ca-certificates gnupg; do
        install_pkg "$pkg"
    done
}
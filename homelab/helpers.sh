# ---------------------------------------
# State Helpers
# ---------------------------------------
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

# ---------------------------------------
# Helpers
# ---------------------------------------
run_cmd() {
    local as_root=false
    if [[ "${1:-}" == "--root" ]]; then
        as_root=true
        shift
    fi

    if [[ "$DRY_RUN" == true ]]; then
        if [[ "$as_root" == true ]]; then
            echo "[DRY RUN] [root] $*"
        else
            echo "[DRY RUN] [user:$REAL_USER] $*"
        fi
        return 0
    fi

    if [[ "$as_root" == true ]]; then
        "$@"
    else
        sudo -u "$REAL_USER" "$@"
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
    # echo "$1"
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
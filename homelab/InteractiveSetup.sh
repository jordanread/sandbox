#!/usr/bin/env bash
set -euo pipefail

. ./helpers.sh
. ./phases/storage.sh
# . ./phases/samba.sh
# . ./phases/docker.sh
# . ./phases/backup.sh

# ---------------------------------------
# Config
# ---------------------------------------
USER_NAME=$(whoami)
HOST_NAME=$(hostname)
HOMELAB_NAME="$HOST_NAME"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE_DIR="$SCRIPT_DIR/templates"
DRY_RUN=true

[[ "${1:-}" == "--apply" ]] && DRY_RUN=false



# ---------------------------------------
# Root check
# ---------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo "Please run with sudo"
    exit 1
fi

# ---------------------------------------
# Banner
# ---------------------------------------
echo "======================================="
echo " Jordan's Homelab - Interactive Setup  "
echo "======================================="


[[ "$DRY_RUN" == true ]] && echo "⚠️⚠️⚠️  DRY RUN MODE (run with --apply to actually make changes) ⚠️⚠️⚠️"



# ---------------------------------------
# Required Phases
# ---------------------------------------

base_config
select_services
setup_base() {
    run_cmd apt update || true
    run_cmd apt full-upgrade -y || true

    for pkg in curl wget htop ufw lsb-release ca-certificates gnupg; do
        install_pkg "$pkg"
    done
}
# ---------------------------------------
# Execution
# ---------------------------------------

run_phase "Base Package Install" setup_base
run_phase "Storage Setup (Required)" setup_storage
# run_phase "Samba Setup" setup_samba
# run_phase "Docker Setup" setup_docker
# run_phase "Tailscale Setup" setup_tailscale
# run_phase "Backup Setup" setup_backup
#run_phase "Dashboard Setup" setup_dashboard
echo ""
echo "Setup complete."
# THIS DOES NOT GET UPDATED. PROBABLY NEED TO CONFIRM THE CORE DIRECTORY
echo "Manifest: $MANIFEST"
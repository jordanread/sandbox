#!/usr/bin/env bash
set -euo pipefail

. ./helpers.sh
. ./phases/base.sh
. ./phases/storage.sh
# . ./phases/samba.sh
# . ./phases/docker.sh
# . ./phases/backup.sh

# ---------------------------------------
# Config
# ---------------------------------------
USER_NAME=$(whoami)
HOST_NAME=$(hostname)
REAL_USER="$SUDO_USER"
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


# ---------------------------------------
# Execution
# ---------------------------------------
base_config
select_services
run_phase "Base Package Install" install_base_packages
[[ "$(get_state INSTALL_STORAGE)" == "true" ]] && run_phase "Storage Setup" setup_storage
[[ "$(get_state INSTALL_SAMBA)" == "true" ]]   && run_phase "Samba Setup" setup_samba
[[ "$(get_state INSTALL_CADDY)" == "true" ]]   && run_phase "Caddy Setup" setup_caddy
[[ "$(get_state INSTALL_DOCKER)" == "true" ]]  && run_phase "Docker Setup" setup_docker
[[ "$(get_state INSTALL_PIHOLE)" == "true" ]]  && run_phase "Pi-hole Setup" setup_pihole
#run_phase "Storage Setup (Required)" setup_storage
# run_phase "Samba Setup" setup_samba
# run_phase "Docker Setup" setup_docker
# run_phase "Tailscale Setup" setup_tailscale
# run_phase "Backup Setup" setup_backup
#run_phase "Dashboard Setup" setup_dashboard
echo ""
echo "Setup complete."
# THIS DOES NOT GET UPDATED. PROBABLY NEED TO CONFIRM THE CORE DIRECTORY
echo "Manifest: $MANIFEST"
echo "State: $STATE_FILE"
cat $STATE_FILE
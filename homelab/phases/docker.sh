setup_docker() {
    echo "Setting up Docker..."

    read -r -p "Enter base domain [hold.flomads]: " BASE_DOMAIN
    BASE_DOMAIN=${BASE_DOMAIN:-hold.flomads}
    # ---------------------------------------
    # Install Docker (idempotent)
    # ---------------------------------------
    if ! command -v docker &>/dev/null; then
        run_cmd apt install -y ca-certificates curl gnupg

        run_cmd install -m 0755 -d /etc/apt/keyrings
        run_cmd bash -c "curl -fsSL https://download.docker.com/linux/debian/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg"

        run_cmd chmod a+r /etc/apt/keyrings/docker.gpg

        run_cmd bash -c "echo \
  \"deb [arch=\$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian \
  \$(. /etc/os-release && echo \$VERSION_CODENAME) stable\" > /etc/apt/sources.list.d/docker.list"

        run_cmd apt update
        run_cmd apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

        log_manifest "Installed Docker"
    else
        echo "Docker already installed"
    fi

    # ---------------------------------------
    # Add user to docker group
    # ---------------------------------------
    run_cmd usermod -aG docker "$USER_NAME"

    # ---------------------------------------
    # Core Docker Paths (LOCAL)
    # ---------------------------------------
    CORE_ROOT="$BASE_DIR/docker/core"
    run_cmd mkdir -p "$CORE_ROOT/data"

    CORE_COMPOSE="$CORE_ROOT/docker-compose.yml"
    # ---------------------------------------
    # Optional Pi-hole selection
    # ---------------------------------------
    ENABLE_PIHOLE=false
    if confirm "Include Pi-hole in core stack?"; then
        ENABLE_PIHOLE=true
    fi

    # ---------------------------------------
    # Generate core docker-compose
    # ---------------------------------------
    if [[ ! -f "$CORE_COMPOSE" ]]; then
        run_cmd cp "$TEMPLATE_DIR/docker-compose.core.yml" "$CORE_COMPOSE"
        run_cmd sed -i "s|__CORE_ROOT__|$CORE_ROOT|g" "$CORE_COMPOSE"
        if [[ "$ENABLE_PIHOLE" == true ]]; then
            if grep -q "pihole:" "$CORE_COMPOSE"; then
                echo "Pi-hole already configured"
            else
                TMP_PIHOLE=$(mktemp)
                run_cmd cp "$TEMPLATE_DIR/docker-compose.pihole.yml" "$TMP_PIHOLE"
                run_cmd bash -c "cat '$TMP_PIHOLE' >> '$CORE_COMPOSE'"
                rm -f "$TMP_PIHOLE"
                log_manifest "Enabled Pi-hole in core stack"
            fi
        fi

        log_manifest "Created core Docker stack"
    else
        echo "Core docker-compose already exists"
    fi

    # ---------------------------------------
    # External Apps Storage
    # ---------------------------------------
    if [[ -f "$BASE_DIR/mount_point" ]]; then
        BASE_STORAGE=$(cat "$BASE_DIR/mount_point")
        APPS_ROOT="$BASE_STORAGE/docker/apps"

        run_cmd mkdir -p "$APPS_ROOT"

        APPS_COMPOSE="$APPS_ROOT/docker-compose.yml"

        if [[ ! -f "$APPS_COMPOSE" ]]; then

        run_cmd cp "$TEMPLATE_DIR/docker-compose.apps.yml" "$APPS_COMPOSE"
        run_cmd sed -i "s|__CORE_ROOT__|$CORE_ROOT|g" "$CORE_COMPOSE"

            log_manifest "Created apps Docker stack at $APPS_ROOT"
        fi
    else
        echo "No external storage detected. Skipping apps stack."
    fi

    # ---------------------------------------
    # Build CaddyFile
    # ---------------------------------------
    CADDYFILE="$CORE_ROOT/Caddyfile"

    if [[ ! -f "$CADDYFILE" ]]; then
        run_cmd bash -c "cat > $CADDYFILE" <<EOF
    {
        auto_https off
    }

    # Default landing page
    :80 {
        respond "Caddy is running"
    }

    # Portainer
    portainer.$BASE_DOMAIN {
        reverse_proxy portainer:9000
    }
EOF
        log_manifest "Created Caddyfile"
        if [[ "$ENABLE_PIHOLE" == true ]]; then
            run_cmd bash -c "cat > $CADDYFILE" <<EOF
    # PiHole
    pihole.$BASE_DOMAIN {
        reverse_proxy pihole:80
    }
EOF
        fi
    fi

    # ---------------------------------------
    # Start core stack
    # ---------------------------------------
    run_cmd docker compose -f "$CORE_COMPOSE" up -d

    echo "Docker setup complete"
    echo "Portainer: http://<your-ip>:9000"
}
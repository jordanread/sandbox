# ---------------------------------------
# 1. Timezone Setup (VPN-aware)
# ---------------------------------------
echo ""
echo "======================================="
echo " Timezone Configuration"
echo "======================================="

CURRENT_TZ=$(timedatectl show --property=Timezone --value 2>/dev/null || echo "Unknown")
DETECTED_TZ=$(curl -s https://ipapi.co/timezone || echo "Unknown")

echo ""
echo "Current system timezone : $CURRENT_TZ"
echo "Detected via IP         : $DETECTED_TZ (may reflect VPN exit node)"
echo ""

echo "Options:"
echo "  1) Use detected timezone"
echo "  2) Keep current timezone"
echo "  3) Enter manually"
echo ""

read -p "Select option [1-3]: " TZ_OPTION

case $TZ_OPTION in
  1)
    SELECTED_TZ=$DETECTED_TZ
    ;;
  2)
    SELECTED_TZ=$CURRENT_TZ
    ;;
  3)
    echo ""
    echo "Listing available timezones (press q to quit):"
    timedatectl list-timezones | less
    read -p "Enter timezone: " SELECTED_TZ
    ;;
  *)
    echo "Invalid option, keeping current timezone."
    SELECTED_TZ=$CURRENT_TZ
    ;;
esac

echo ""
echo "Setting timezone to: $SELECTED_TZ"
sudo timedatectl set-timezone "$SELECTED_TZ"

# ---------------------------------------
# 10. MOTD Timezone Check
# ---------------------------------------
echo ""
echo "Setting up MOTD timezone checker..."
sudo tee /etc/update-motd.d/99-timezone-check > /dev/null <<'EOF'
#!/bin/bash
CURRENT=$(timedatectl show --property=Timezone --value 2>/dev/null)
DETECTED=$(curl -s https://ipapi.co/timezone 2>/dev/null)
if [ -n "$DETECTED" ] && [ "$CURRENT" != "$DETECTED" ]; then
  echo ""
  echo "⚠ Timezone mismatch detected"
  echo "Configured : $CURRENT"
  echo "Detected   : $DETECTED (via IP, may reflect VPN)"
  echo ""
  echo "If this is due to VPN usage, you can ignore this."
  echo "Otherwise, update with:"
  echo "  sudo timedatectl set-timezone $DETECTED"
fi
EOF
sudo chmod +x /etc/update-motd.d/99-timezone-check
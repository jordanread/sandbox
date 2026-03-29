# ---------------------------------------
# 1. Drive Selection
# ---------------------------------------
echo ""
echo "Available drives:"
lsblk -f

echo ""
read -p "Enter UUID of external drive (or leave blank to skip - assumes ext4, be careful!): " DRIVE_UUID

if [[ -n "$DRIVE_UUID" ]]; then
  sudo mkdir -p /mnt/20tb

  echo "Adding to /etc/fstab..."
  echo "UUID=$DRIVE_UUID /mnt/20tb ext4 defaults,noatime,nofail 0 2" | sudo tee -a /etc/fstab

  sudo mount -a || true

  if mountpoint -q /mnt/20tb; then
    echo "Drive mounted successfully."
  else
    echo "WARNING: Drive not mounted."
  fi
fi
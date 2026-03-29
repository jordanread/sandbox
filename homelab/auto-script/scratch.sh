#!/usr/bin/env bash
set -e

echo "======================================="
echo "   Jordan's homelab auto setup"
echo "======================================="

USER_NAME=$(whoami)

read -p "Enter UUID of external drive (or leave blank to skip - assumes ext4, be careful!): " DRIVE_UUID

echo "$DRIVE_UUID" 
# ---------------------------------------
# 1. Docker Install
# ---------------------------------------
echo ""
echo "Installing Docker..."
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker $USER_NAME
newgrp docker # Don't need to log out and log back in for this session
echo ""
echo "Current user added to docker group and implemented for this session..."


#!/bin/bash

# Quick Deploy Script for Solana Trading RPC
# Run with: sudo bash quick-deploy.sh

set -e

echo "========================================="
echo "Solana Trading RPC - Quick Deploy Script"
echo "========================================="
echo ""

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Check if running as root
if [ "$EUID" -ne 0 ]; then 
    echo -e "${RED}Please run as root (use sudo)${NC}"
    exit 1
fi

# Function to check command success
check_status() {
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ $1 completed successfully${NC}"
    else
        echo -e "${RED}✗ $1 failed${NC}"
        exit 1
    fi
}

# Step 1: System Updates
echo -e "${YELLOW}Step 1: Updating system packages...${NC}"
apt update && apt upgrade -y
check_status "System update"

# Step 2: Install Dependencies
echo -e "${YELLOW}Step 2: Installing dependencies...${NC}"
apt install -y curl wget git build-essential pkg-config libssl-dev libudev-dev nginx bc jq
check_status "Dependencies installation"

# Step 3: Apply System Optimizations
echo -e "${YELLOW}Step 3: Applying system optimizations...${NC}"
chmod +x /workspace/optimize-trading-sysctl.sh
/workspace/optimize-trading-sysctl.sh
check_status "System optimizations"

# Step 4: Install Solana (if not already installed)
if ! command -v solana &> /dev/null; then
    echo -e "${YELLOW}Step 4: Installing Solana...${NC}"
    sh -c "$(curl -sSfL https://release.solana.com/stable/install)"
    export PATH="/root/.local/share/solana/install/active_release/bin:$PATH"
    echo 'export PATH="/root/.local/share/solana/install/active_release/bin:$PATH"' >> ~/.bashrc
    check_status "Solana installation"
else
    echo -e "${GREEN}✓ Solana already installed${NC}"
fi

# Step 5: Create Directory Structure
echo -e "${YELLOW}Step 5: Creating directory structure...${NC}"
mkdir -p /root/sol/bin
mkdir -p /root/sol/ledger
mkdir -p /root/sol/accounts
mkdir -p /root/sol/snapshot
check_status "Directory creation"

# Step 6: Setup Validator Keypair
echo -e "${YELLOW}Step 6: Setting up validator keypair...${NC}"
if [ ! -f /root/sol/bin/validator-keypair.json ]; then
    solana-keygen new -o /root/sol/bin/validator-keypair.json --no-bip39-passphrase
    check_status "Keypair generation"
else
    echo -e "${GREEN}✓ Keypair already exists${NC}"
fi

# Step 7: Download Yellowstone Plugin
echo -e "${YELLOW}Step 7: Installing Yellowstone gRPC plugin...${NC}"
if [ ! -d /root/sol/bin/yellowstone-grpc-geyser-release ]; then
    cd /root/sol/bin
    wget -q https://github.com/rpcpool/yellowstone-grpc/releases/latest/download/yellowstone-grpc-geyser-release.tar.gz
    tar -xzf yellowstone-grpc-geyser-release.tar.gz
    rm yellowstone-grpc-geyser-release.tar.gz
    cd -
    check_status "Yellowstone plugin installation"
else
    echo -e "${GREEN}✓ Yellowstone plugin already installed${NC}"
fi

# Step 8: Copy Configuration Files
echo -e "${YELLOW}Step 8: Copying configuration files...${NC}"
cp /workspace/trading-rpc.sh /root/sol/bin/
cp /workspace/yellowstone-trading-config.json /root/sol/bin/yellowstone-config.json
chmod +x /root/sol/bin/trading-rpc.sh
chmod +x /workspace/monitor-trading-rpc.sh
check_status "Configuration files"

# Step 9: Setup Systemd Service
echo -e "${YELLOW}Step 9: Setting up systemd service...${NC}"
cp /workspace/sol-trading.service /etc/systemd/system/
systemctl daemon-reload
check_status "Systemd service setup"

# Step 10: Configure Nginx
echo -e "${YELLOW}Step 10: Configuring Nginx proxy...${NC}"
cp /workspace/nginx-rpc-proxy.conf /etc/nginx/sites-available/solana-rpc
ln -sf /etc/nginx/sites-available/solana-rpc /etc/nginx/sites-enabled/
rm -f /etc/nginx/sites-enabled/default
nginx -t
systemctl restart nginx
check_status "Nginx configuration"

# Step 11: Setup Firewall
echo -e "${YELLOW}Step 11: Configuring firewall...${NC}"
chmod +x /workspace/setup-firewall.sh
/workspace/setup-firewall.sh
check_status "Firewall configuration"

# Step 12: Download Snapshot (Optional)
echo -e "${YELLOW}Step 12: Snapshot download...${NC}"
echo "Do you want to download a snapshot for faster sync? (y/n)"
read -r response
if [[ "$response" =~ ^[Yy]$ ]]; then
    echo "Downloading snapshot from Solana Foundation..."
    cd /root/sol/ledger
    wget -O snapshot.tar.zst http://api.mainnet-beta.solana.com/snapshot.tar.zst
    tar -I zstd -xf snapshot.tar.zst
    rm snapshot.tar.zst
    cd -
    check_status "Snapshot download"
else
    echo -e "${YELLOW}Skipping snapshot download - node will sync from genesis${NC}"
fi

# Step 13: Start the Service
echo -e "${YELLOW}Step 13: Starting Solana Trading RPC...${NC}"
systemctl enable sol-trading.service
systemctl start sol-trading.service
check_status "Service start"

# Step 14: Final Checks
echo ""
echo "========================================="
echo -e "${GREEN}Deployment Complete!${NC}"
echo "========================================="
echo ""
echo "Important Information:"
echo "----------------------"
echo "1. RPC Endpoint: http://localhost:8899"
echo "2. Nginx Proxy: http://localhost:8080"
echo "3. WebSocket: ws://localhost:8900"
echo "4. Yellowstone gRPC: http://localhost:10900"
echo ""
echo "Useful Commands:"
echo "----------------"
echo "Check service status: systemctl status sol-trading.service"
echo "View logs: journalctl -u sol-trading.service -f"
echo "Monitor node: /workspace/monitor-trading-rpc.sh"
echo "Update whitelist: /usr/local/bin/update-rpc-whitelist.sh"
echo ""
echo "Next Steps:"
echo "-----------"
echo "1. Wait for node to sync (check with monitoring script)"
echo "2. Configure IP whitelist in /etc/ufw/whitelist.txt"
echo "3. Test RPC endpoints with your trading bot"
echo "4. Monitor performance and adjust settings as needed"
echo ""
echo -e "${YELLOW}Note: Full sync may take 12-24 hours without snapshot${NC}"
echo -e "${GREEN}Happy Trading!${NC}"
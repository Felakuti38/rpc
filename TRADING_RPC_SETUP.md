# Solana Trading RPC Node Setup Guide

## Overview
This is a highly optimized Solana RPC node configuration specifically designed for high-frequency trading bots. It features:
- **Non-voting validator** (no stake required)
- **Private RPC** with enhanced security
- **Aggressive snapshot pruning** to minimize disk usage
- **Ultra-low latency** optimizations
- **Production mainnet-beta** configuration

## Key Features

### Performance Optimizations
- 16 dedicated RPC threads with high priority
- BBR TCP congestion control for optimal network performance
- Aggressive memory and cache tuning
- CPU affinity and real-time scheduling
- Minimal snapshot intervals with automatic pruning
- Disabled unnecessary metrics and tracing

### Trading-Specific Features
- Full RPC API with transaction history
- Extended transaction metadata storage
- WebSocket subscriptions for real-time updates
- Account indexing for major DEXes (Raydium, Orca, Jupiter, Serum)
- Token account indexing for fast queries
- Optimized for SPL tokens and NFTs

### Security Features
- Private RPC (localhost only by default)
- Nginx reverse proxy with rate limiting
- UFW firewall with DDoS protection
- IP whitelisting support
- Connection limits per IP

## System Requirements

### Minimum Hardware
- **CPU**: 16+ cores (AMD Ryzen 9 5950X or Intel i9-12900K recommended)
- **RAM**: 256GB (384GB+ recommended for optimal performance)
- **Storage**: 2TB+ NVMe SSD (Gen4 recommended)
- **Network**: 1Gbps+ symmetric connection
- **OS**: Ubuntu 22.04 LTS

### Recommended Hardware
- **CPU**: 32+ cores (AMD EPYC or Intel Xeon)
- **RAM**: 512GB ECC
- **Storage**: 4TB+ NVMe SSD in RAID 0
- **Network**: 10Gbps connection

## Quick Installation

### 1. System Preparation
```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install dependencies
sudo apt install -y curl wget git build-essential pkg-config libssl-dev libudev-dev nginx

# Apply system optimizations
sudo chmod +x /workspace/optimize-trading-sysctl.sh
sudo /workspace/optimize-trading-sysctl.sh
```

### 2. Install Solana
```bash
# Install Solana CLI
sh -c "$(curl -sSfL https://release.solana.com/stable/install)"
export PATH="/root/.local/share/solana/install/active_release/bin:$PATH"

# Verify installation
solana --version
```

### 3. Setup Validator Keypair
```bash
# Create directories
mkdir -p /root/sol/bin
mkdir -p /root/sol/ledger
mkdir -p /root/sol/accounts
mkdir -p /root/sol/snapshot

# Generate keypair (or copy existing)
solana-keygen new -o /root/sol/bin/validator-keypair.json
```

### 4. Install Yellowstone gRPC Plugin
```bash
cd /root/sol/bin
wget https://github.com/rpcpool/yellowstone-grpc/releases/latest/download/yellowstone-grpc-geyser-release.tar.gz
tar -xzf yellowstone-grpc-geyser-release.tar.gz
```

### 5. Configure and Start the Node

```bash
# Copy configuration files
sudo cp /workspace/trading-rpc.sh /root/sol/bin/
sudo cp /workspace/yellowstone-trading-config.json /root/sol/bin/yellowstone-config.json
sudo chmod +x /root/sol/bin/trading-rpc.sh

# Copy systemd service
sudo cp /workspace/sol-trading.service /etc/systemd/system/

# Start the service
sudo systemctl daemon-reload
sudo systemctl enable sol-trading.service
sudo systemctl start sol-trading.service

# Check status
sudo systemctl status sol-trading.service
sudo journalctl -u sol-trading.service -f
```

### 6. Setup Nginx Proxy (Optional but Recommended)
```bash
# Copy Nginx configuration
sudo cp /workspace/nginx-rpc-proxy.conf /etc/nginx/sites-available/solana-rpc
sudo ln -s /etc/nginx/sites-available/solana-rpc /etc/nginx/sites-enabled/
sudo rm /etc/nginx/sites-enabled/default

# Test and reload Nginx
sudo nginx -t
sudo systemctl reload nginx
```

### 7. Configure Firewall
```bash
sudo chmod +x /workspace/setup-firewall.sh
sudo /workspace/setup-firewall.sh

# Add your trading bot IPs to whitelist
sudo nano /etc/ufw/whitelist.txt
sudo /usr/local/bin/update-rpc-whitelist.sh
```

## Monitoring

### Real-time Monitoring
```bash
# Make monitoring script executable
chmod +x /workspace/monitor-trading-rpc.sh

# Run monitoring
/workspace/monitor-trading-rpc.sh
```

### Check Node Health
```bash
# Check if node is synced
curl -X POST -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","id":1,"method":"getHealth"}' \
  http://localhost:8899

# Get current slot
curl -X POST -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","id":1,"method":"getSlot"}' \
  http://localhost:8899

# Check version
curl -X POST -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","id":1,"method":"getVersion"}' \
  http://localhost:8899
```

### Log Files
- Main log: `/root/solana-trading-rpc.log`
- System log: `sudo journalctl -u sol-trading.service -f`
- Nginx log: `/var/log/nginx/access.log`

## Performance Tuning

### Adjust Based on Hardware
Edit `/root/sol/bin/trading-rpc.sh`:
- **More RAM**: Increase `--accounts-db-cache-limit-mb`
- **More CPU**: Increase `--rpc-threads`
- **Faster SSD**: Decrease snapshot intervals

### Network Optimization
For co-located trading bots:
1. Use Unix sockets instead of TCP
2. Disable compression
3. Increase buffer sizes

## Maintenance

### Update Solana Version
```bash
solana-install update
sudo systemctl restart sol-trading.service
```

### Clear Old Snapshots
```bash
# Automated via configuration, but can manually clean:
find /root/sol/snapshot -name "*.tar.zst" -mtime +2 -delete
```

### Restart Node
```bash
sudo systemctl restart sol-trading.service
```

## Troubleshooting

### Node Not Syncing
1. Check network connectivity
2. Verify entrypoints are reachable
3. Check disk space
4. Review logs for errors

### High Latency
1. Check CPU usage
2. Verify network congestion
3. Adjust RPC thread count
4. Enable CPU performance mode

### Out of Memory
1. Increase swap (not recommended)
2. Reduce cache limits
3. Enable more aggressive pruning
4. Add more RAM

## Security Best Practices

1. **Never expose RPC directly to internet**
2. **Always use IP whitelisting**
3. **Enable rate limiting via Nginx**
4. **Monitor for suspicious activity**
5. **Keep software updated**
6. **Use separate keypair for validator identity**
7. **Implement API key authentication for production**

## API Endpoints

### JSON-RPC
- Local: `http://localhost:8899`
- Nginx Proxy: `http://localhost:8080`

### WebSocket
- Local: `ws://localhost:8900`
- Nginx Proxy: `ws://localhost:8080/ws`

### Yellowstone gRPC
- Local: `http://localhost:10900`

## Support and Resources

- [Solana Documentation](https://docs.solana.com)
- [Solana Discord](https://discord.gg/solana)
- [Solana Tech Discord](https://discord.gg/solanatech)
- Monitor performance at [validators.app](https://validators.app)

## License
This configuration is provided as-is for educational and operational purposes.
#!/bin/bash

# Firewall Configuration for Solana Trading RPC
# Secure the node while allowing necessary connections

echo "Setting up firewall rules for Solana Trading RPC..."

# Install UFW if not present
if ! command -v ufw &> /dev/null; then
    apt-get update && apt-get install -y ufw
fi

# Reset UFW to defaults
ufw --force reset

# Default policies
ufw default deny incoming
ufw default allow outgoing
ufw default deny routed

# Allow SSH (adjust port if using custom SSH port)
ufw allow 22/tcp comment 'SSH'

# Allow Solana gossip port
ufw allow 8001/udp comment 'Solana Gossip'

# Allow Solana RPC (only from localhost by default)
# To allow external access, uncomment and modify:
# ufw allow from 192.168.1.0/24 to any port 8899 comment 'Solana RPC - Internal'
# ufw allow from YOUR_BOT_IP to any port 8899 comment 'Solana RPC - Trading Bot'

# Allow Nginx proxy (if using)
# ufw allow 8080/tcp comment 'Nginx RPC Proxy'

# Allow Yellowstone gRPC (only from localhost)
# ufw allow from 127.0.0.1 to any port 10900 comment 'Yellowstone gRPC'

# Allow dynamic port range for Solana
ufw allow 8000:8020/tcp comment 'Solana Dynamic Ports'
ufw allow 8000:8020/udp comment 'Solana Dynamic Ports UDP'

# Rate limiting for RPC port (if exposed)
# ufw limit 8899/tcp comment 'Rate limit RPC'

# DDoS Protection Rules
# Limit connections per IP
iptables -A INPUT -p tcp --dport 8899 -m connlimit --connlimit-above 50 -j REJECT
iptables -A INPUT -p tcp --dport 8080 -m connlimit --connlimit-above 100 -j REJECT

# SYN flood protection
iptables -A INPUT -p tcp --syn -m limit --limit 1/s --limit-burst 3 -j ACCEPT
iptables -A INPUT -p tcp --syn -j DROP

# Port scanning protection
iptables -N port-scanning
iptables -A port-scanning -p tcp --tcp-flags SYN,ACK,FIN,RST RST -m limit --limit 1/s --limit-burst 2 -j RETURN
iptables -A port-scanning -j DROP

# Invalid packets
iptables -A INPUT -m conntrack --ctstate INVALID -j DROP
iptables -A INPUT -p tcp --tcp-flags ALL NONE -j DROP
iptables -A INPUT -p tcp --tcp-flags ALL ALL -j DROP

# ICMP flood protection
iptables -A INPUT -p icmp -m limit --limit 1/s --limit-burst 1 -j ACCEPT
iptables -A INPUT -p icmp -j DROP

# Save iptables rules
iptables-save > /etc/iptables/rules.v4

# Create IP whitelist file
cat > /etc/ufw/whitelist.txt << 'EOF'
# Add trusted IP addresses here (one per line)
# Example:
# 192.168.1.100
# 10.0.0.0/24
EOF

# Script to update whitelist
cat > /usr/local/bin/update-rpc-whitelist.sh << 'EOF'
#!/bin/bash
# Update firewall whitelist for RPC access

WHITELIST="/etc/ufw/whitelist.txt"
RPC_PORT=8899

# Remove old RPC rules
ufw delete allow $RPC_PORT 2>/dev/null

# Add new rules from whitelist
while IFS= read -r ip; do
    # Skip comments and empty lines
    [[ "$ip" =~ ^#.*$ ]] && continue
    [[ -z "$ip" ]] && continue
    
    echo "Adding RPC access for: $ip"
    ufw allow from "$ip" to any port $RPC_PORT comment "Solana RPC - $ip"
done < "$WHITELIST"

ufw reload
echo "Whitelist updated successfully!"
EOF

chmod +x /usr/local/bin/update-rpc-whitelist.sh

# Enable UFW
ufw --force enable

# Show status
ufw status verbose

echo "Firewall configuration completed!"
echo ""
echo "Important notes:"
echo "1. RPC port 8899 is only accessible from localhost by default"
echo "2. To allow external access, edit /etc/ufw/whitelist.txt and run:"
echo "   sudo /usr/local/bin/update-rpc-whitelist.sh"
echo "3. Consider using the Nginx proxy on port 8080 for rate limiting"
echo "4. Monitor /var/log/ufw.log for blocked connection attempts"
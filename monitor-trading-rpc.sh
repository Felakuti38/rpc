#!/bin/bash

# Solana Trading RPC Health Monitor
# Monitors critical metrics for trading bot performance

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# RPC Configuration
RPC_URL="http://127.0.0.1:8899"
YELLOWSTONE_URL="http://127.0.0.1:10900"
PROMETHEUS_URL="http://127.0.0.1:8999/metrics"

# Thresholds
SLOT_LAG_WARNING=50
SLOT_LAG_CRITICAL=150
RESPONSE_TIME_WARNING=100  # ms
RESPONSE_TIME_CRITICAL=500 # ms

# Function to check RPC health
check_rpc_health() {
    echo -e "${BLUE}=== Solana Trading RPC Health Check ===${NC}"
    echo -e "Timestamp: $(date '+%Y-%m-%d %H:%M:%S')\n"
    
    # Check if RPC is responding
    if ! curl -s -X POST -H "Content-Type: application/json" \
        -d '{"jsonrpc":"2.0","id":1,"method":"getHealth"}' \
        $RPC_URL > /dev/null 2>&1; then
        echo -e "${RED}[CRITICAL] RPC is not responding!${NC}"
        return 1
    fi
    
    # Get node version
    VERSION=$(curl -s -X POST -H "Content-Type: application/json" \
        -d '{"jsonrpc":"2.0","id":1,"method":"getVersion"}' \
        $RPC_URL | jq -r '.result."solana-core"')
    echo -e "Node Version: ${GREEN}$VERSION${NC}"
    
    # Get cluster info
    CLUSTER=$(curl -s -X POST -H "Content-Type: application/json" \
        -d '{"jsonrpc":"2.0","id":1,"method":"getClusterNodes"}' \
        $RPC_URL | jq '.result | length')
    echo -e "Cluster Nodes: ${GREEN}$CLUSTER${NC}"
    
    # Check slot info
    SLOT_INFO=$(curl -s -X POST -H "Content-Type: application/json" \
        -d '{"jsonrpc":"2.0","id":1,"method":"getSlot"}' \
        $RPC_URL)
    CURRENT_SLOT=$(echo $SLOT_INFO | jq -r '.result')
    
    # Get highest slot
    HIGHEST_SLOT=$(curl -s -X POST -H "Content-Type: application/json" \
        -d '{"jsonrpc":"2.0","id":1,"method":"getHighestSnapshotSlot"}' \
        $RPC_URL | jq -r '.result.full')
    
    # Calculate slot lag
    if [ ! -z "$CURRENT_SLOT" ] && [ ! -z "$HIGHEST_SLOT" ]; then
        SLOT_LAG=$((HIGHEST_SLOT - CURRENT_SLOT))
        
        if [ $SLOT_LAG -lt $SLOT_LAG_WARNING ]; then
            echo -e "Slot Lag: ${GREEN}$SLOT_LAG slots${NC}"
        elif [ $SLOT_LAG -lt $SLOT_LAG_CRITICAL ]; then
            echo -e "Slot Lag: ${YELLOW}$SLOT_LAG slots (WARNING)${NC}"
        else
            echo -e "Slot Lag: ${RED}$SLOT_LAG slots (CRITICAL)${NC}"
        fi
    fi
    
    echo -e "Current Slot: $CURRENT_SLOT"
    echo -e "Highest Slot: $HIGHEST_SLOT"
}

# Function to check performance metrics
check_performance() {
    echo -e "\n${BLUE}=== Performance Metrics ===${NC}"
    
    # Test RPC response time
    START_TIME=$(date +%s%N)
    curl -s -X POST -H "Content-Type: application/json" \
        -d '{"jsonrpc":"2.0","id":1,"method":"getSlot"}' \
        $RPC_URL > /dev/null
    END_TIME=$(date +%s%N)
    RESPONSE_TIME=$(((END_TIME - START_TIME) / 1000000))
    
    if [ $RESPONSE_TIME -lt $RESPONSE_TIME_WARNING ]; then
        echo -e "RPC Response Time: ${GREEN}${RESPONSE_TIME}ms${NC}"
    elif [ $RESPONSE_TIME -lt $RESPONSE_TIME_CRITICAL ]; then
        echo -e "RPC Response Time: ${YELLOW}${RESPONSE_TIME}ms (WARNING)${NC}"
    else
        echo -e "RPC Response Time: ${RED}${RESPONSE_TIME}ms (CRITICAL)${NC}"
    fi
    
    # Get recent performance samples
    PERF_SAMPLES=$(curl -s -X POST -H "Content-Type: application/json" \
        -d '{"jsonrpc":"2.0","id":1,"method":"getRecentPerformanceSamples","params":[1]}' \
        $RPC_URL | jq -r '.result[0]')
    
    if [ ! -z "$PERF_SAMPLES" ] && [ "$PERF_SAMPLES" != "null" ]; then
        TPS=$(echo $PERF_SAMPLES | jq -r '.numTransactions / .samplePeriodSecs' | xargs printf "%.0f")
        echo -e "Current TPS: ${GREEN}$TPS${NC}"
    fi
}

# Function to check system resources
check_system_resources() {
    echo -e "\n${BLUE}=== System Resources ===${NC}"
    
    # CPU Usage
    CPU_USAGE=$(top -bn1 | grep "Cpu(s)" | sed "s/.*, *\([0-9.]*\)%* id.*/\1/" | awk '{print 100 - $1}')
    echo -e "CPU Usage: ${GREEN}${CPU_USAGE}%${NC}"
    
    # Memory Usage
    MEM_INFO=$(free -m | awk 'NR==2{printf "%.1f%%\t%dMB\t%dMB", $3*100/$2, $3, $2}')
    echo -e "Memory Usage: ${GREEN}$MEM_INFO${NC}"
    
    # Disk Usage for ledger
    if [ -d "/root/sol/ledger" ]; then
        LEDGER_SIZE=$(du -sh /root/sol/ledger 2>/dev/null | cut -f1)
        LEDGER_USAGE=$(df -h /root/sol/ledger 2>/dev/null | awk 'NR==2 {print $5}')
        echo -e "Ledger Size: ${GREEN}$LEDGER_SIZE${NC} (${LEDGER_USAGE} of disk used)"
    fi
    
    # Network connections
    CONNECTIONS=$(ss -tan | grep :8899 | wc -l)
    echo -e "RPC Connections: ${GREEN}$CONNECTIONS${NC}"
    
    # Check for zombie processes
    ZOMBIES=$(ps aux | awk '$8 ~ /^[Zz]/' | wc -l)
    if [ $ZOMBIES -gt 0 ]; then
        echo -e "Zombie Processes: ${YELLOW}$ZOMBIES (WARNING)${NC}"
    fi
}

# Function to check WebSocket subscriptions
check_websocket() {
    echo -e "\n${BLUE}=== WebSocket Status ===${NC}"
    
    WS_CONNECTIONS=$(ss -tan | grep :8900 | wc -l)
    echo -e "WebSocket Connections: ${GREEN}$WS_CONNECTIONS${NC}"
    
    # Check pubsub subscriptions if available
    PUBSUB_STATUS=$(curl -s -X POST -H "Content-Type: application/json" \
        -d '{"jsonrpc":"2.0","id":1,"method":"getHealth"}' \
        $RPC_URL)
    
    if [ $? -eq 0 ]; then
        echo -e "PubSub Status: ${GREEN}Active${NC}"
    else
        echo -e "PubSub Status: ${RED}Inactive${NC}"
    fi
}

# Function to check recent blocks
check_recent_blocks() {
    echo -e "\n${BLUE}=== Recent Block Production ===${NC}"
    
    # Get recent block production
    BLOCK_PRODUCTION=$(curl -s -X POST -H "Content-Type: application/json" \
        -d '{"jsonrpc":"2.0","id":1,"method":"getBlockProduction"}' \
        $RPC_URL | jq -r '.result.value')
    
    if [ ! -z "$BLOCK_PRODUCTION" ] && [ "$BLOCK_PRODUCTION" != "null" ]; then
        BLOCKS_PRODUCED=$(echo $BLOCK_PRODUCTION | jq -r '.byIdentity | to_entries | .[0].value[0]' 2>/dev/null)
        LEADER_SLOTS=$(echo $BLOCK_PRODUCTION | jq -r '.byIdentity | to_entries | .[0].value[1]' 2>/dev/null)
        
        if [ ! -z "$BLOCKS_PRODUCED" ] && [ ! -z "$LEADER_SLOTS" ] && [ "$LEADER_SLOTS" != "0" ]; then
            SUCCESS_RATE=$(echo "scale=2; $BLOCKS_PRODUCED * 100 / $LEADER_SLOTS" | bc)
            echo -e "Block Production Rate: ${GREEN}${SUCCESS_RATE}%${NC}"
        fi
    fi
    
    # Get latest blockhash
    BLOCKHASH=$(curl -s -X POST -H "Content-Type: application/json" \
        -d '{"jsonrpc":"2.0","id":1,"method":"getLatestBlockhash"}' \
        $RPC_URL | jq -r '.result.value.blockhash' | cut -c1-16)
    echo -e "Latest Blockhash: ${GREEN}${BLOCKHASH}...${NC}"
}

# Function to check critical accounts
check_critical_accounts() {
    echo -e "\n${BLUE}=== Critical Account Monitoring ===${NC}"
    
    # Check if key DEX programs are indexed
    PROGRAMS=(
        "675kPX9MHTjS2zt1qfr1NYHuzeLXfQM9H24wFSUt1Mp8:Raydium"
        "whirLbMiicVdio4qvUfM5KAg6Ct8VwpYzGff3uctyCc:Orca"
        "JUP6LkbZbjS1jKKwapdHNy74zcZ3tLUZoi5QNyVTaV4:Jupiter"
        "9xQeWvG816bUx9EPjHmaT23yvVM2ZWbrrpZb9PusVFin:Serum"
    )
    
    for PROGRAM in "${PROGRAMS[@]}"; do
        IFS=':' read -r PROGRAM_ID NAME <<< "$PROGRAM"
        ACCOUNT_INFO=$(curl -s -X POST -H "Content-Type: application/json" \
            -d "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"getAccountInfo\",\"params\":[\"$PROGRAM_ID\"]}" \
            $RPC_URL | jq -r '.result.value')
        
        if [ "$ACCOUNT_INFO" != "null" ] && [ ! -z "$ACCOUNT_INFO" ]; then
            echo -e "$NAME: ${GREEN}✓ Indexed${NC}"
        else
            echo -e "$NAME: ${YELLOW}⚠ Not indexed${NC}"
        fi
    done
}

# Function to generate alert
send_alert() {
    local SEVERITY=$1
    local MESSAGE=$2
    
    echo -e "\n${RED}[ALERT - $SEVERITY] $MESSAGE${NC}"
    
    # Add your alerting mechanism here (webhook, email, etc.)
    # Example: Send to Discord/Telegram webhook
    # curl -X POST -H "Content-Type: application/json" \
    #     -d "{\"content\":\"[$SEVERITY] $MESSAGE\"}" \
    #     "$WEBHOOK_URL"
}

# Main monitoring loop
main() {
    clear
    
    while true; do
        check_rpc_health
        check_performance
        check_system_resources
        check_websocket
        check_recent_blocks
        check_critical_accounts
        
        echo -e "\n${BLUE}=== Next check in 30 seconds ===${NC}"
        echo -e "Press Ctrl+C to exit"
        
        sleep 30
        clear
    done
}

# Run main function if script is executed directly
if [ "${BASH_SOURCE[0]}" == "${0}" ]; then
    main
fi
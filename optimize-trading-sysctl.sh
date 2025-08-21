#!/bin/bash

# Solana Trading RPC - System Optimizations for Ultra-Low Latency
# Apply with: sudo sysctl -p /etc/sysctl.d/99-solana-trading.conf

cat > /etc/sysctl.d/99-solana-trading.conf << 'EOF'
# Network Core Settings
net.core.netdev_max_backlog = 30000
net.core.rmem_max = 268435456
net.core.wmem_max = 268435456
net.core.rmem_default = 134217728
net.core.wmem_default = 134217728
net.core.optmem_max = 134217728
net.core.somaxconn = 65535
net.core.netdev_budget = 600
net.core.netdev_budget_usecs = 8000
net.core.busy_poll = 50
net.core.busy_read = 50
net.core.default_qdisc = fq
net.core.rps_sock_flow_entries = 32768

# TCP Optimizations for Trading
net.ipv4.tcp_rmem = 4096 131072 268435456
net.ipv4.tcp_wmem = 4096 65536 268435456
net.ipv4.tcp_mem = 786432 1048576 268435456
net.ipv4.tcp_congestion_control = bbr
net.ipv4.tcp_fastopen = 3
net.ipv4.tcp_fastopen_blackhole_timeout_sec = 0
net.ipv4.tcp_timestamps = 1
net.ipv4.tcp_tw_reuse = 1
net.ipv4.tcp_fin_timeout = 10
net.ipv4.tcp_keepalive_time = 60
net.ipv4.tcp_keepalive_intvl = 10
net.ipv4.tcp_keepalive_probes = 3
net.ipv4.tcp_synack_retries = 2
net.ipv4.tcp_syn_retries = 2
net.ipv4.tcp_syncookies = 1
net.ipv4.tcp_max_syn_backlog = 8192
net.ipv4.tcp_max_tw_buckets = 2000000
net.ipv4.tcp_mtu_probing = 1
net.ipv4.tcp_base_mss = 1024
net.ipv4.tcp_low_latency = 1
net.ipv4.tcp_no_metrics_save = 1
net.ipv4.tcp_moderate_rcvbuf = 1
net.ipv4.tcp_autocorking = 0
net.ipv4.tcp_ecn = 2
net.ipv4.tcp_ecn_fallback = 1
net.ipv4.tcp_sack = 1
net.ipv4.tcp_fack = 1
net.ipv4.tcp_dsack = 1
net.ipv4.tcp_adv_win_scale = 2
net.ipv4.tcp_slow_start_after_idle = 0
net.ipv4.tcp_notsent_lowat = 16384
net.ipv4.tcp_retries2 = 8

# UDP Optimizations
net.ipv4.udp_rmem_min = 134217728
net.ipv4.udp_wmem_min = 134217728
net.core.netdev_tstamp_prequeue = 0

# IP Settings
net.ipv4.ip_local_port_range = 10000 65535
net.ipv4.ip_forward = 0
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0
net.ipv4.icmp_echo_ignore_broadcasts = 1
net.ipv4.icmp_ignore_bogus_error_responses = 1
net.ipv4.conf.all.log_martians = 0
net.ipv4.conf.default.log_martians = 0
net.ipv4.route.flush = 1

# IPv6 Settings (disable if not needed)
net.ipv6.conf.all.disable_ipv6 = 1
net.ipv6.conf.default.disable_ipv6 = 1
net.ipv6.conf.lo.disable_ipv6 = 1

# Virtual Memory for Solana
vm.swappiness = 1
vm.max_map_count = 3000000
vm.overcommit_memory = 1
vm.overcommit_ratio = 95
vm.dirty_ratio = 40
vm.dirty_background_ratio = 5
vm.dirty_expire_centisecs = 12000
vm.dirty_writeback_centisecs = 1000
vm.min_free_kbytes = 3000000
vm.zone_reclaim_mode = 0
vm.vfs_cache_pressure = 50
vm.stat_interval = 60
vm.page-cluster = 0
vm.panic_on_oom = 0

# Kernel Optimizations
kernel.sched_migration_cost_ns = 5000000
kernel.sched_autogroup_enabled = 0
kernel.sched_tunable_scaling = 0
kernel.sched_latency_ns = 1000000
kernel.sched_min_granularity_ns = 100000
kernel.sched_wakeup_granularity_ns = 25000
kernel.timer_migration = 0
kernel.hung_task_timeout_secs = 600
kernel.panic = 10
kernel.panic_on_oops = 1
kernel.pid_max = 4194304
kernel.threads-max = 4194304
kernel.numa_balancing = 0
kernel.sched_rt_runtime_us = -1

# File System
fs.file-max = 5000000
fs.nr_open = 5000000
fs.inotify.max_user_watches = 524288
fs.inotify.max_user_instances = 8192
fs.aio-max-nr = 1048576

# Security Hardening
kernel.dmesg_restrict = 1
kernel.kptr_restrict = 2
kernel.yama.ptrace_scope = 1
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.secure_redirects = 0
net.ipv4.conf.default.secure_redirects = 0
EOF

# Apply settings
sysctl -p /etc/sysctl.d/99-solana-trading.conf

# CPU Governor Settings
echo "Setting CPU governor to performance mode..."
for cpu in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
    echo performance > $cpu 2>/dev/null
done

# Disable CPU frequency scaling
for cpu in /sys/devices/system/cpu/cpu*/cpufreq/; do
    if [ -f "$cpu/scaling_max_freq" ] && [ -f "$cpu/scaling_min_freq" ]; then
        cat "$cpu/scaling_max_freq" > "$cpu/scaling_min_freq" 2>/dev/null
    fi
done

# Disable Intel pstate if present
if [ -f /sys/devices/system/cpu/intel_pstate/no_turbo ]; then
    echo 0 > /sys/devices/system/cpu/intel_pstate/no_turbo
fi

# IRQ Affinity Optimization
echo "Optimizing IRQ affinity..."
# Move IRQs away from CPU cores 0-3 (reserve for Solana)
for irq in $(ls /proc/irq/); do
    if [ -f "/proc/irq/$irq/smp_affinity_list" ]; then
        echo "4-63" > /proc/irq/$irq/smp_affinity_list 2>/dev/null
    fi
done

# Transparent Huge Pages
echo madvise > /sys/kernel/mm/transparent_hugepage/enabled
echo madvise > /sys/kernel/mm/transparent_hugepage/defrag
echo 0 > /sys/kernel/mm/transparent_hugepage/khugepaged/defrag

# NUMA Settings
if [ -f /proc/sys/kernel/numa_balancing ]; then
    echo 0 > /proc/sys/kernel/numa_balancing
fi

# Disable swap if exists
swapoff -a

# Set ulimits
cat > /etc/security/limits.d/99-solana-trading.conf << 'EOF'
* soft nofile 2000000
* hard nofile 2000000
* soft nproc 1000000
* hard nproc 1000000
* soft memlock unlimited
* hard memlock unlimited
* soft stack unlimited
* hard stack unlimited
* soft core unlimited
* hard core unlimited
* soft priority -20
* hard priority -20
* soft nice -20
* hard nice -20
* soft rtprio 99
* hard rtprio 99
EOF

echo "System optimizations for Solana Trading RPC applied successfully!"
echo "Please reboot the system for all changes to take effect."
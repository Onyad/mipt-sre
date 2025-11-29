# ETCD Troubleshooting Guide

This guide helps diagnose and fix common ETCD cluster issues.

## 🔧 Quick Diagnostics

### Run the Debug Script
```bash
# Make it executable first
chmod +x scripts/debug-etcd.sh

# Run comprehensive diagnostics
./scripts/debug-etcd.sh
```

### Manual Checks
```bash
# Check ETCD service status
ansible etcd -i ansible/inventories/production/hosts.yml -m systemd -a "name=etcd"

# Check ETCD logs
ansible etcd -i ansible/inventories/production/hosts.yml -m command -a "journalctl -u etcd.service --no-pager -n 50"

# Test ETCD health
ansible etcd-1 -i ansible/inventories/production/hosts.yml -m command -a "ETCDCTL_API=3 /usr/local/bin/etcdctl endpoint health --endpoints=http://127.0.0.1:2379"
```

## 🚨 Common Issues & Solutions

### 1. ETCD Service Won't Start

**Symptoms:**
- `systemctl status etcd` shows failed
- Logs show configuration errors

**Solutions:**

#### Check Configuration Syntax
```bash
# Validate ETCD config
ansible etcd-1 -i ansible/inventories/production/hosts.yml -m command -a "/usr/local/bin/etcd --config-file=/etc/etcd/etcd.yml --dry-run"

# Check generated config
ansible etcd-1 -i ansible/inventories/production/hosts.yml -m command -a "cat /etc/etcd/etcd.yml"
```

#### Fix Common Config Issues
- **Wrong IP addresses**: Ensure `ansible_facts.default_ipv4.address` is correct
- **Port conflicts**: Make sure ports 2379 and 2380 are available
- **Directory permissions**: Check `/var/lib/etcd` ownership

```bash
# Fix directory permissions
ansible etcd -i ansible/inventories/production/hosts.yml -m file -a "path=/var/lib/etcd owner=etcd group=etcd mode=0755 recurse=yes"
```

#### Clean Data Directory
```bash
# Stop ETCD first
ansible etcd -i ansible/inventories/production/hosts.yml -m systemd -a "name=etcd state=stopped"

# Clean data for fresh start
ansible etcd -i ansible/inventories/production/hosts.yml -m file -a "path=/var/lib/etcd/member state=absent"

# Restart ETCD
ansible etcd -i ansible/inventories/production/hosts.yml -m systemd -a "name=etcd state=started"
```

### 2. ETCD Cluster Not Forming

**Symptoms:**
- Only one node shows as healthy
- `etcdctl member list` shows only one member
- Nodes can't communicate

**Solutions:**

#### Check Network Connectivity
```bash
# Test connectivity between nodes
ansible etcd-1 -i ansible/inventories/production/hosts.yml -m command -a "nc -zv <etcd-2-ip> 2380"
ansible etcd-1 -i ansible/inventories/production/hosts.yml -m command -a "nc -zv <etcd-3-ip> 2380"
```

#### Check Firewall
```bash
# Ensure ports are open
ansible etcd -i ansible/inventories/production/hosts.yml -m command -a "sudo ufw allow 2379,2380/tcp"
# or
ansible etcd -i ansible/inventories/production/hosts.yml -m command -a "sudo iptables -I INPUT -p tcp --dport 2379:2380 -j ACCEPT"
```

#### Verify Cluster Configuration
Check that all nodes have the same `initial-cluster` configuration:
```bash
ansible etcd -i ansible/inventories/production/hosts.yml -m command -a "grep 'initial-cluster:' /etc/etcd/etcd.yml"
```

### 3. ETCD Port Not Listening

**Symptoms:**
- `netstat` doesn't show ports 2379/2380
- Connection refused errors

**Solutions:**

#### Check Process Status
```bash
# Is ETCD running?
ansible etcd -i ansible/inventories/production/hosts.yml -m command -a "pgrep -f etcd"

# Check what's listening on ports
ansible etcd -i ansible/inventories/production/hosts.yml -m command -a "netstat -tlnp | grep -E ':(2379|2380)'"
```

#### Check Binding Configuration
ETCD might be binding to wrong interface. Ensure config has:
```yaml
listen-client-urls: http://{{ ansible_facts.default_ipv4.address }}:2379,http://127.0.0.1:2379
listen-peer-urls: http://{{ ansible_facts.default_ipv4.address }}:2380
```

### 4. Permission Issues

**Symptoms:**
- "Permission denied" errors
- ETCD can't write to data directory

**Solutions:**
```bash
# Check ownership
ansible etcd -i ansible/inventories/production/hosts.yml -m command -a "ls -la /var/lib/etcd"

# Fix ownership
ansible etcd -i ansible/inventories/production/hosts.yml -m file -a "path=/var/lib/etcd owner=etcd group=etcd recurse=yes"

# Check config file permissions
ansible etcd -i ansible/inventories/production/hosts.yml -m file -a "path=/etc/etcd/etcd.yml owner=etcd group=etcd mode=0644"
```

### 5. Resource Issues

**Symptoms:**
- ETCD crashes or restarts
- Out of memory errors
- Disk space issues

**Solutions:**
```bash
# Check disk space
ansible etcd -i ansible/inventories/production/hosts.yml -m command -a "df -h /var/lib/etcd"

# Check memory usage
ansible etcd -i ansible/inventories/production/hosts.yml -m command -a "free -h"

# Check ETCD process resources
ansible etcd -i ansible/inventories/production/hosts.yml -m command -a "ps aux | grep etcd"
```

## 🔍 Advanced Debugging

### Manual ETCD Testing
```bash
# Connect to ETCD directly
ansible etcd-1 -i ansible/inventories/production/hosts.yml -m command -a "ETCDCTL_API=3 /usr/local/bin/etcdctl --endpoints=http://127.0.0.1:2379"

# Inside ETCDCTL shell:
# put /test/key "hello"
# get /test/key
# member list
# endpoint health
# endpoint status
```

### Check Cluster State
```bash
# Get detailed cluster status
ansible etcd-1 -i ansible/inventories/production/hosts.yml -m command -a "ETCDCTL_API=3 /usr/local/bin/etcdctl endpoint status --endpoints=http://127.0.0.1:2379 -w table"

# Check cluster health
ansible etcd-1 -i ansible/inventories/production/hosts.yml -m command -a "ETCDCTL_API=3 /usr/local/bin/etcdctl cluster-health"
```

### Monitor ETCD Logs in Real-time
```bash
# Watch logs on all nodes
ansible etcd -i ansible/inventories/production/hosts.yml -m shell -a "sudo journalctl -u etcd.service -f"
```

## 🛠️ Recovery Procedures

### Complete Cluster Reset
```bash
# 1. Stop ETCD on all nodes
ansible etcd -i ansible/inventories/production/hosts.yml -m systemd -a "name=etcd state=stopped"

# 2. Clean data directories
ansible etcd -i ansible/inventories/production/hosts.yml -m file -a "path=/var/lib/etcd/member state=absent"

# 3. Verify configurations
ansible etcd -i ansible/inventories/production/hosts.yml -m command -a "cat /etc/etcd/etcd.yml"

# 4. Start ETCD nodes sequentially
ansible etcd-1 -i ansible/inventories/production/hosts.yml -m systemd -a "name=etcd state=started"
sleep 10
ansible etcd-2 -i ansible/inventories/production/hosts.yml -m systemd -a "name=etcd state=started"
sleep 10
ansible etcd-3 -i ansible/inventories/production/hosts.yml -m systemd -a "name=etcd state=started"

# 5. Verify cluster
ansible etcd-1 -i ansible/inventories/production/hosts.yml -m command -a "ETCDCTL_API=3 /usr/local/bin/etcdctl member list --endpoints=http://127.0.0.1:2379"
```

## 📋 Health Checklist

### Pre-deployment Checks
- [ ] All nodes can SSH to each other
- [ ] Ports 2379 and 2380 are open
- [ ] Sufficient disk space (>1GB for ETCD)
- [ ] Sufficient memory (>512MB per node)
- [ ] Correct time synchronization (NTP)

### Post-deployment Checks
- [ ] ETCD service is running on all nodes
- [ ] All nodes are listening on correct ports
- [ ] Cluster health shows all nodes as healthy
- [ ] Member list shows all 3 nodes
- [ ] Put/get operations work correctly

## 🆘 Getting Help

If you're still stuck:

1. **Run the debug script**: `./scripts/debug-etcd.sh`
2. **Collect logs**: 
   ```bash
   ansible etcd -i ansible/inventories/production/hosts.yml -m command -a "journalctl -u etcd.service > /tmp/etcd-logs.txt"
   ```
3. **Check configurations**:
   ```bash
   ansible etcd -i ansible/inventories/production/hosts.yml -m command -a "cat /etc/etcd/etcd.yml > /tmp/etcd-config.txt"
   ```
4. **Verify network**:
   ```bash
   ansible etcd -i ansible/inventories/production/hosts.yml -m command -a "netstat -tlnp > /tmp/network-status.txt"
   ```

Share these files when asking for help!
#!/bin/bash

# ETCD Debug Script
# This script helps diagnose ETCD cluster issues

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
ANSIBLE_DIR="$(dirname "$0")/../ansible"
INVENTORY="$ANSIBLE_DIR/inventories/production/hosts.yml"

echo -e "${BLUE}=== ETCD Cluster Debug Script ===${NC}"
echo

# Function to print section header
print_section() {
    echo -e "${YELLOW}=== $1 ===${NC}"
}

# Function to print success
print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

# Function to print error
print_error() {
    echo -e "${RED}✗ $1${NC}"
}

# Function to print info
print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

# Check if Ansible is available
if ! command -v ansible &> /dev/null; then
    print_error "Ansible is not installed or not in PATH"
    exit 1
fi

print_success "Ansible found: $(ansible --version | head -1)"

# Check inventory file
if [ ! -f "$INVENTORY" ]; then
    print_error "Inventory file not found: $INVENTORY"
    exit 1
fi

print_success "Inventory file found: $INVENTORY"

# Test SSH connectivity to ETCD nodes
print_section "Testing SSH Connectivity to ETCD Nodes"

for node in etcd-1 etcd-2 etcd-3; do
    echo -n "Testing connection to $node... "
    if ansible "$node" -i "$INVENTORY" -m ping &>/dev/null; then
        print_success "OK"
    else
        print_error "FAILED"
        echo -e "${RED}  Run: ansible $node -i $INVENTORY -m ping${NC}"
    fi
done

# Gather facts from ETCD nodes
print_section "Gathering System Facts"

echo "Getting IP addresses and system info..."
ansible etcd -i "$INVENTORY" -m setup -a "gather_subset=network" | grep -E "(ansible_hostname|ansible_default_ipv4|ansible_distribution)"

# Check ETCD installation
print_section "Checking ETCD Installation"

echo "Checking if ETCD binaries exist..."
ansible etcd -i "$INVENTORY" -m command -a "ls -la /usr/local/bin/etcd*" || print_error "ETCD binaries not found"

echo "Checking ETCD version..."
ansible etcd -i "$INVENTORY" -m command -a "/usr/local/bin/etcd --version" || print_error "Cannot get ETCD version"

# Check ETCD configuration
print_section "Checking ETCD Configuration"

echo "Displaying ETCD configuration..."
ansible etcd-1 -i "$INVENTORY" -m command -a "cat /etc/etcd/etcd.yml" || print_error "Cannot read ETCD config"

# Check ETCD service status
print_section "Checking ETCD Service Status"

echo "Checking ETCD service status..."
ansible etcd -i "$INVENTORY" -m systemd -a "name=etcd" || print_error "Cannot check ETCD service"

echo "Getting ETCD service logs..."
for node in etcd-1 etcd-2 etcd-3; do
    echo -e "${BLUE}=== $node logs ===${NC}"
    ansible "$node" -i "$INVENTORY" -m command -a "journalctl -u etcd.service --no-pager -n 20" || print_error "Cannot get logs from $node"
    echo
done

# Check network connectivity
print_section "Checking Network Connectivity"

echo "Checking if ETCD ports are listening..."
ansible etcd -i "$INVENTORY" -m command -a "netstat -tlnp | grep -E ':(2379|2380)'" || print_error "Ports not listening"

echo "Testing connectivity between ETCD nodes..."
ansible etcd-1 -i "$INVENTORY" -m command -a "nc -zv $(ansible etcd-2 -i "$INVENTORY" -m setup -a "gather_subset=network" | grep 'ansible_default_ipv4' | grep -o 'address: [^[:space:]]*' | cut -d' ' -f2) 2380" || print_error "etcd-1 cannot connect to etcd-2:2380"

# Check ETCD cluster health
print_section "Checking ETCD Cluster Health"

echo "Testing ETCD endpoint health..."
for node in etcd-1 etcd-2 etcd-3; do
    node_ip=$(ansible "$node" -i "$INVENTORY" -m setup -a "gather_subset=network" | grep 'ansible_default_ipv4' | grep -o 'address: [^[:space:]]*' | cut -d' ' -f2)
    echo -n "Testing $node ($node_ip:2379)... "
    if ansible "$node" -i "$INVENTORY" -m command -a "ETCDCTL_API=3 /usr/local/bin/etcdctl endpoint health --endpoints=http://$node_ip:2379" &>/dev/null; then
        print_success "HEALTHY"
    else
        print_error "UNHEALTHY"
    fi
done

# Check ETCD cluster members
print_section "Checking ETCD Cluster Members"

echo "Getting cluster member list..."
ansible etcd-1 -i "$INVENTORY" -m command -a "ETCDCTL_API=3 /usr/local/bin/etcdctl member list --endpoints=http://127.0.0.1:2379" || print_error "Cannot get member list"

# Test ETCD functionality
print_section "Testing ETCD Functionality"

echo "Testing put/get operations..."
ansible etcd-1 -i "$INVENTORY" -m command -a "ETCDCTL_API=3 /usr/local/bin/etcdctl --endpoints=http://127.0.0.1:2379 put /debug/test 'hello-world' && ETCDCTL_API=3 /usr/local/bin/etcdctl --endpoints=http://127.0.0.1:2379 get /debug/test" || print_error "ETCD functionality test failed"

# Check file permissions
print_section "Checking File Permissions"

echo "Checking ETCD data directory permissions..."
ansible etcd -i "$INVENTORY" -m command -a "ls -la /var/lib/etcd" || print_error "Cannot check data directory"

echo "Checking ETCD config file permissions..."
ansible etcd -i "$INVENTORY" -m command -a "ls -la /etc/etcd/etcd.yml" || print_error "Cannot check config file"

# Check system resources
print_section "Checking System Resources"

echo "Checking disk space..."
ansible etcd -i "$INVENTORY" -m command -a "df -h /var/lib/etcd" || print_error "Cannot check disk space"

echo "Checking memory usage..."
ansible etcd -i "$INVENTORY" -m command -a "free -h" || print_error "Cannot check memory"

echo "Checking ETCD process resource usage..."
ansible etcd -i "$INVENTORY" -m command -a "ps aux | grep etcd" || print_error "Cannot check process usage"

# Summary
print_section "Debug Summary"

echo "If ETCD is still not working, check the following:"
echo "1. All ETCD nodes can communicate with each other on ports 2379 and 2380"
echo "2. ETCD configuration is correct (check /etc/etcd/etcd.yml)"
echo "3. File permissions are correct for etcd user"
echo "4. Sufficient disk space and memory"
echo "5. No firewall blocking ETCD ports"
echo
echo "Common fixes:"
echo "- Clean ETCD data directory: sudo rm -rf /var/lib/etcd/member"
echo "- Restart ETCD service: sudo systemctl restart etcd"
echo "- Check logs: sudo journalctl -u etcd -f"
echo
echo -e "${GREEN}Debug script completed!${NC}"
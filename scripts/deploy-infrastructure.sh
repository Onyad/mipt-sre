#!/bin/bash

# MFTI Autobase - Infrastructure Deployment Script
# This script deploys the complete PostgreSQL HA cluster with ETCD and HAProxy

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
ANSIBLE_DIR="$PROJECT_DIR/ansible"
INVENTORY_FILE="$ANSIBLE_DIR/inventories/production/hosts.yml"

# Logging function
log() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
    exit 1
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    log "Checking prerequisites..."
    
    # Check if Ansible is installed
    if ! command -v ansible &> /dev/null; then
        error "Ansible is not installed. Please install Ansible 2.9+"
    fi
    
    # Check Ansible version
    ANSIBLE_VERSION=$(ansible --version | head -n1 | cut -d' ' -f2)
    log "Found Ansible version: $ANSIBLE_VERSION"
    
    # Check if inventory file exists
    if [[ ! -f "$INVENTORY_FILE" ]]; then
        error "Inventory file not found: $INVENTORY_FILE"
    fi
    
    # Check SSH connectivity to all hosts
    log "Checking SSH connectivity to infrastructure hosts..."
    if ! ansible all -i "$INVENTORY_FILE" -m ping &> /dev/null; then
        error "Cannot connect to some hosts. Check SSH configuration and inventory file."
    fi
    
    success "Prerequisites check passed"
}

# Validate inventory configuration
validate_inventory() {
    log "Validating inventory configuration..."
    
    # Check if all required groups exist
    if ! ansible-inventory -i "$INVENTORY_FILE" --list | grep -q '"etcd"'; then
        error "ETCD group not found in inventory"
    fi
    
    if ! ansible-inventory -i "$INVENTORY_FILE" --list | grep -q '"postgres"'; then
        error "PostgreSQL group not found in inventory"
    fi
    
    if ! ansible-inventory -i "$INVENTORY_FILE" --list | grep -q '"haproxy"'; then
        error "HAProxy group not found in inventory"
    fi
    
    # Check if we have the correct number of nodes
    ETCD_NODES=$(ansible-inventory -i "$INVENTORY_FILE" --list | jq -r '.etcd.hosts | length' 2>/dev/null || echo "0")
    POSTGRES_NODES=$(ansible-inventory -i "$INVENTORY_FILE" --list | jq -r '.postgres.hosts | length' 2>/dev/null || echo "0")
    HAPROXY_NODES=$(ansible-inventory -i "$INVENTORY_FILE" --list | jq -r '.haproxy.hosts | length' 2>/dev/null || echo "0")
    
    if [[ "$ETCD_NODES" != "3" ]]; then
        error "Expected 3 ETCD nodes, found $ETCD_NODES"
    fi
    
    if [[ "$POSTGRES_NODES" != "3" ]]; then
        error "Expected 3 PostgreSQL nodes, found $POSTGRES_NODES"
    fi
    
    if [[ "$HAPROXY_NODES" != "1" ]]; then
        error "Expected 1 HAProxy node, found $HAPROXY_NODES"
    fi
    
    success "Inventory validation passed"
}

# Deploy ETCD cluster
deploy_etcd() {
    log "Deploying ETCD cluster..."
    
    cd "$ANSIBLE_DIR"
    ansible-playbook -i "$INVENTORY_FILE" playbooks/etcd-cluster.yml
    
    # Verify ETCD cluster health
    log "Verifying ETCD cluster health..."
    sleep 10  # Give ETCD time to start
    
    if ! ansible etcd -i "$INVENTORY_FILE" -m shell -a "ETCDCTL_API=3 /usr/local/bin/etcdctl --endpoints=http://localhost:2379 endpoint health" | grep -q "is healthy"; then
        error "ETCD cluster health check failed"
    fi
    
    success "ETCD cluster deployed successfully"
}

# Deploy PostgreSQL with Patroni
deploy_postgresql() {
    log "Deploying PostgreSQL with Patroni..."
    
    cd "$ANSIBLE_DIR"
    ansible-playbook -i "$INVENTORY_FILE" playbooks/postgresql-cluster.yml
    
    # Verify Patroni cluster health
    log "Verifying Patroni cluster health..."
    sleep 30  # Give Patroni time to initialize
    
    for i in {1..5}; do
        if ansible postgres -i "$INVENTORY_FILE" -m uri -a "url=http://localhost:8008/health" | grep -q '"status": 200'; then
            break
        fi
        log "Waiting for Patroni to be ready... (attempt $i/5)"
        sleep 15
    done
    
    # Check cluster status
    if ! ansible postgres-1 -i "$INVENTORY_FILE" -m uri -a "url=http://localhost:8008/cluster" | grep -q '"healthy": true'; then
        error "Patroni cluster health check failed"
    fi
    
    success "PostgreSQL with Patroni deployed successfully"
}

# Deploy HAProxy
deploy_haproxy() {
    log "Deploying HAProxy..."
    
    cd "$ANSIBLE_DIR"
    ansible-playbook -i "$INVENTORY_FILE" playbooks/haproxy-setup.yml
    
    # Verify HAProxy is running
    log "Verifying HAProxy configuration..."
    sleep 10
    
    HAPROXY_HOST=$(ansible-inventory -i "$INVENTORY_FILE" --host haproxy-1 | jq -r '.ansible_host')
    
    # Check if HAProxy is listening on the required ports
    if ! nc -z "$HAPROXY_HOST" 5000; then
        error "HAProxy is not listening on port 5000"
    fi
    
    if ! nc -z "$HAPROXY_HOST" 8404; then
        error "HAProxy is not listening on port 8404 (stats)"
    fi
    
    success "HAProxy deployed successfully"
}

# Validate complete deployment
validate_deployment() {
    log "Validating complete deployment..."
    
    HAPROXY_HOST=$(ansible-inventory -i "$INVENTORY_FILE" --host haproxy-1 | jq -r '.ansible_host')
    
    # Test database connection through HAProxy
    log "Testing database connection through HAProxy..."
    
    # We can't test actual connection without credentials, but we can test the port
    if nc -z "$HAPROXY_HOST" 5000 && nc -z "$HAPROXY_HOST" 5001; then
        success "HAProxy database endpoints are accessible"
    else
        error "HAProxy database endpoints are not accessible"
    fi
    
    # Check HAProxy stats
    if curl -s "http://$HAPROXY_HOST:8404/stats" | grep -q "Statistics Report"; then
        success "HAProxy statistics are accessible"
    else
        warning "HAProxy statistics might not be accessible"
    fi
    
    success "Infrastructure deployment validation completed"
}

# Generate deployment report
generate_report() {
    log "Generating deployment report..."
    
    REPORT_FILE="$PROJECT_DIR/deployment-report-$(date +%Y%m%d-%H%M%S).txt"
    
    {
        echo "MFTI Autobase Infrastructure Deployment Report"
        echo "=============================================="
        echo "Deployment Date: $(date)"
        echo ""
        echo "ETCD Cluster:"
        ansible etcd -i "$INVENTORY_FILE" -m shell -a "ETCDCTL_API=3 /usr/local/bin/etcdctl --endpoints=http://localhost:2379 endpoint health" 2>/dev/null || echo "ETCD health check failed"
        echo ""
        echo "Patroni Cluster:"
        ansible postgres-1 -i "$INVENTORY_FILE" -m uri -a "url=http://localhost:8008/cluster" 2>/dev/null || echo "Patroni cluster check failed"
        echo ""
        echo "HAProxy Status:"
        HAPROXY_HOST=$(ansible-inventory -i "$INVENTORY_FILE" --host haproxy-1 | jq -r '.ansible_host')
        echo "HAProxy Host: $HAPROXY_HOST"
        echo "Port 5000 (ReadWrite): $(nc -z "$HAPROXY_HOST" 5000 && echo "Open" || echo "Closed")"
        echo "Port 5001 (ReadOnly): $(nc -z "$HAPROXY_HOST" 5001 && echo "Open" || echo "Closed")"
        echo "Port 8404 (Stats): $(nc -z "$HAPROXY_HOST" 8404 && echo "Open" || echo "Closed")"
        echo ""
        echo "Connection Information:"
        echo "Read-Write Database: postgresql://user:pass@$HAPROXY_HOST:5000/autobase"
        echo "Read-Only Database: postgresql://user:pass@$HAPROXY_HOST:5001/autobase"
        echo "HAProxy Statistics: http://$HAPROXY_HOST:8404/stats"
    } > "$REPORT_FILE"
    
    success "Deployment report generated: $REPORT_FILE"
}

# Main execution
main() {
    log "Starting MFTI Autobase infrastructure deployment..."
    
    check_prerequisites
    validate_inventory
    deploy_etcd
    deploy_postgresql
    deploy_haproxy
    validate_deployment
    generate_report
    
    success "Infrastructure deployment completed successfully!"
    log "Please check the deployment report for connection information and next steps."
}

# Handle script interruption
trap 'error "Script interrupted by user"' INT

# Run main function
main "$@"
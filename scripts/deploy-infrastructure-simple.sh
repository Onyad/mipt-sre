#!/bin/bash

set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}🏗️ Deploying Infrastructure with Ansible${NC}"

# Variables
INVENTORY="ansible/inventories/production/hosts.yml"
PLAYBOOK="ansible/playbooks/deploy-all.yml"
# PLAYBOOK="ansible/playbooks/postgresql.yml"

# Deploy infrastructure
echo -e "${YELLOW}🔧 Running Ansible playbook with vault${NC}"
ansible-playbook -i $INVENTORY $PLAYBOOK --vault-password-file=.vault_pass

echo -e "${GREEN}✅ Infrastructure deployed!${NC}"
echo -e "${YELLOW}🔍 Check services:${NC}"
echo "ETCD: ssh -p 34022 ubuntu@77.105.182.79 'sudo systemctl status etcd'"
echo "PostgreSQL: ssh -p 34023 ubuntu@77.105.182.79 'sudo systemctl status patroni'"
echo "HAProxy: ssh -p 34028 ubuntu@77.105.182.79 'sudo systemctl status haproxy'"
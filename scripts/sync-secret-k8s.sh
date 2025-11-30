#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
ANSIBLE_VAULT_FILE="./ansible/inventories/production/group_vars/postgres/vault.yml"
COMMON_CONFIG_FILE="./config/common.yml"
NAMESPACE="sre-cource-student-14"
SECRET_NAME="mfti-backend-secrets"


echo -e "${GREEN}🔄 Syncing secrets to Kubernetes...${NC}"

# Get passwords from vault (this will prompt for vault password)
echo -e "${YELLOW}📖 Reading passwords from Ansible vault...${NC}"

# Extract passwords using ansible-vault view and grep (with vault password file)
POSTGRES_PASSWORD=$(ansible-vault view --vault-password-file=.vault_pass "$ANSIBLE_VAULT_FILE" | grep 'vault_postgres_password:' | cut -d'"' -f2)
REPLICATOR_PASSWORD=$(ansible-vault view --vault-password-file=.vault_pass "$ANSIBLE_VAULT_FILE" | grep 'vault_replicator_password:' | cut -d'"' -f2)
ADMIN_PASSWORD=$(ansible-vault view --vault-password-file=.vault_pass "$ANSIBLE_VAULT_FILE" | grep 'vault_admin_password:' | cut -d'"' -f2)

if [ -z "$POSTGRES_PASSWORD" ]; then
    echo -e "${RED}❌ Failed to extract postgres password from vault${NC}"
    exit 1
fi

# Generate connection string
DB_HOST=$(yq '.database.connection.host' $COMMON_CONFIG_FILE)
DB_PORT=$(yq '.database.connection.master_port' $COMMON_CONFIG_FILE)
DB_NAME=$(yq '.database.name' $COMMON_CONFIG_FILE)
DB_USER=$(yq '.database.app_username' $COMMON_CONFIG_FILE)

CONNECTION_STRING="Host=${DB_HOST};Port=${DB_PORT};Database=${DB_NAME};Username=${DB_USER};Password=${POSTGRES_PASSWORD};Connection Idle Lifetime=10;Connection Pruning Interval=10;Keepalive=10;Command Timeout=30;Timeout=15;Internal Command Timeout=60"

echo -e "${YELLOW}🎯 Creating/Updating Kubernetes secret in namespace: $NAMESPACE${NC}"

# Create/update secret
kubectl create secret generic "$SECRET_NAME" \
    --from-literal=database-connection-string="$CONNECTION_STRING" \
    --namespace="$NAMESPACE" \
    --dry-run=client -o yaml | kubectl apply -f -

echo -e "${GREEN}✅ Secrets synced to Kubernetes successfully${NC}"
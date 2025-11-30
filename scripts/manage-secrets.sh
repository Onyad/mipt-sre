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

# Functions
print_usage() {
    echo -e "${BLUE}Usage: $0 [command]${NC}"
    echo -e "${YELLOW}Commands:${NC}"
    echo "  encrypt-vault     - Encrypt Ansible vault file"
    echo "  decrypt-vault     - Decrypt Ansible vault file"
    echo "  edit-vault        - Edit Ansible vault file"
    echo "  sync-to-k8s       - Sync secrets from Ansible vault to Kubernetes"
    echo "  generate-password - Generate secure password"
    echo "  help              - Show this help message"
}

check_dependencies() {
    if ! command -v ansible-vault &> /dev/null; then
        echo -e "${RED}❌ ansible-vault is not installed${NC}"
        exit 1
    fi
    
    if ! command -v kubectl &> /dev/null; then
        echo -e "${RED}❌ kubectl is not installed${NC}"
        exit 1
    fi
    
    if ! command -v base64 &> /dev/null; then
        echo -e "${RED}❌ base64 is not available${NC}"
        exit 1
    fi
}

encrypt_vault() {
    echo -e "${GREEN}🔒 Encrypting Ansible vault...${NC}"
    if [ -f "$ANSIBLE_VAULT_FILE" ]; then
        ansible-vault encrypt "$ANSIBLE_VAULT_FILE"
        echo -e "${GREEN}✅ Vault encrypted successfully${NC}"
    else
        echo -e "${RED}❌ Vault file not found: $ANSIBLE_VAULT_FILE${NC}"
        exit 1
    fi
}

decrypt_vault() {
    echo -e "${GREEN}🔓 Decrypting Ansible vault...${NC}"
    if [ -f "$ANSIBLE_VAULT_FILE" ]; then
        ansible-vault decrypt "$ANSIBLE_VAULT_FILE"
        echo -e "${GREEN}✅ Vault decrypted successfully${NC}"
    else
        echo -e "${RED}❌ Vault file not found: $ANSIBLE_VAULT_FILE${NC}"
        exit 1
    fi
}

edit_vault() {
    echo -e "${GREEN}✏️  Editing Ansible vault...${NC}"
    if [ -f "$ANSIBLE_VAULT_FILE" ]; then
        ansible-vault edit "$ANSIBLE_VAULT_FILE"
        echo -e "${GREEN}✅ Vault edited successfully${NC}"
    else
        echo -e "${RED}❌ Vault file not found: $ANSIBLE_VAULT_FILE${NC}"
        exit 1
    fi
}

sync_to_k8s() {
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
        --from-literal=database-host="$DB_HOST" \
        --from-literal=database-port="$DB_PORT" \
        --from-literal=database-name="$DB_NAME" \
        --from-literal=database-username="$DB_USER" \
        --from-literal=database-password="$POSTGRES_PASSWORD" \
        --from-literal=database-connection-string="$CONNECTION_STRING" \
        --namespace="$NAMESPACE" \
        --dry-run=client -o yaml | kubectl apply -f -
    
    echo -e "${GREEN}✅ Secrets synced to Kubernetes successfully${NC}"
}

generate_password() {
    echo -e "${GREEN}🔑 Generating secure password...${NC}"
    
    # Generate 32-character password with special characters
    PASSWORD=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-25)
    
    echo -e "${BLUE}Generated password: ${PASSWORD}${NC}"
    echo -e "${YELLOW}💡 Copy this password to your Ansible vault${NC}"
    
    # Copy to clipboard if available
    if command -v pbcopy &> /dev/null; then
        echo "$PASSWORD" | pbcopy
        echo -e "${GREEN}✅ Password copied to clipboard${NC}"
    elif command -v xclip &> /dev/null; then
        echo "$PASSWORD" | xclip -selection clipboard
        echo -e "${GREEN}✅ Password copied to clipboard${NC}"
    fi
}

# Main logic
case "${1:-help}" in
    encrypt-vault)
        check_dependencies
        encrypt_vault
        ;;
    decrypt-vault)
        check_dependencies
        decrypt_vault
        ;;
    edit-vault)
        check_dependencies
        edit_vault
        ;;
    sync-to-k8s)
        check_dependencies
        sync_to_k8s
        ;;
    generate-password)
        generate_password
        ;;
    help|*)
        print_usage
        ;;
esac
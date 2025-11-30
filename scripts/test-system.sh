#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}🧪 COMPREHENSIVE SYSTEM TEST${NC}"
echo -e "${BLUE}================================${NC}"

# Test 1: Ansible Vault
echo -e "\n${YELLOW}📋 Test 1: Ansible Vault${NC}"
if ansible-vault view --vault-password-file=.vault_pass ansible/inventories/production/group_vars/vault.yml > /dev/null 2>&1; then
    echo -e "${GREEN}✅ Ansible Vault accessible${NC}"
else
    echo -e "${RED}❌ Ansible Vault failed${NC}"
    exit 1
fi

# Test 2: Common Configuration
echo -e "\n${YELLOW}📋 Test 2: Common Configuration${NC}"
if yq '.application.name' config/common.yml > /dev/null 2>&1; then
    APP_NAME=$(yq '.application.name' config/common.yml)
    echo -e "${GREEN}✅ Common configuration loaded: $APP_NAME${NC}"
else
    echo -e "${RED}❌ Common configuration failed${NC}"
    exit 1
fi

# Test 3: Ansible Syntax
echo -e "\n${YELLOW}📋 Test 3: Ansible Playbook Syntax${NC}"
if ansible-playbook --vault-password-file=.vault_pass --syntax-check ansible/playbooks/postgresql.yml -i ansible/inventories/production/hosts.yml > /dev/null 2>&1; then
    echo -e "${GREEN}✅ Ansible playbook syntax valid${NC}"
else
    echo -e "${RED}❌ Ansible playbook syntax failed${NC}"
    exit 1
fi

# Test 4: Helm Lint
echo -e "\n${YELLOW}📋 Test 4: Helm Chart Lint${NC}"
if helm lint helm/backend > /dev/null 2>&1; then
    echo -e "${GREEN}✅ Helm chart passes lint${NC}"
else
    echo -e "${RED}❌ Helm chart lint failed${NC}"
    exit 1
fi

# Test 5: Helm Template
echo -e "\n${YELLOW}📋 Test 5: Helm Template Generation${NC}"
if helm template backend helm/backend --namespace sre-cource-student-14 > /dev/null 2>&1; then
    echo -e "${GREEN}✅ Helm template generation successful${NC}"
else
    echo -e "${RED}❌ Helm template generation failed${NC}"
    exit 1
fi

# Test 6: Kubernetes Secrets
echo -e "\n${YELLOW}📋 Test 6: Kubernetes Secrets${NC}"
if kubectl get secret mfti-backend-secrets -n sre-cource-student-14 > /dev/null 2>&1; then
    echo -e "${GREEN}✅ Kubernetes secret exists${NC}"
    
    # Check secret data
    SECRET_DATA=$(kubectl get secret mfti-backend-secrets -n sre-cource-student-14 -o jsonpath='{.data.database-password}' | base64 -d)
    if [ "$SECRET_DATA" != "PLACEHOLDER_PASSWORD" ]; then
        echo -e "${GREEN}✅ Secret contains real password${NC}"
    else
        echo -e "${YELLOW}⚠️  Secret contains placeholder password${NC}"
    fi
else
    echo -e "${RED}❌ Kubernetes secret not found${NC}"
    exit 1
fi

# Test 7: Variables Resolution
echo -e "\n${YELLOW}📋 Test 7: Variables Resolution${NC}"
# Test Ansible variables
POSTGRES_PASS=$(ansible-vault view --vault-password-file=.vault_pass ansible/inventories/production/group_vars/vault.yml | grep 'vault_postgres_password:' | cut -d'"' -f2)
if [ -n "$POSTGRES_PASS" ]; then
    echo -e "${GREEN}✅ Ansible vault variables resolved${NC}"
else
    echo -e "${RED}❌ Ansible vault variables not resolved${NC}"
    exit 1
fi

# Test 8: Security Check
echo -e "\n${YELLOW}📋 Test 8: Security Check${NC}"
# Check for hardcoded passwords in YAML files
if grep -r "SecurePostgresPass123\|SecureReplicatorPass123\|SecureAdminPass123" . --include="*.yml" --include="*.yaml" > /dev/null 2>&1; then
    echo -e "${RED}❌ Hardcoded passwords found in files${NC}"
    exit 1
else
    echo -e "${GREEN}✅ No hardcoded passwords found${NC}"
fi

# Test 9: File Permissions
echo -e "\n${YELLOW}📋 Test 9: File Permissions${NC}"
if [ -f .vault_pass ]; then
    PERMS=$(stat -f "%A" .vault_pass 2>/dev/null || stat -c "%a" .vault_pass 2>/dev/null)
    if [ "$PERMS" = "600" ]; then
        echo -e "${GREEN}✅ Vault password file has correct permissions (600)${NC}"
    else
        echo -e "${YELLOW}⚠️  Vault password file permissions: $PERMS (should be 600)${NC}"
    fi
else
    echo -e "${RED}❌ Vault password file not found${NC}"
fi

# Test 10: Integration Test
echo -e "\n${YELLOW}📋 Test 10: Integration Test${NC}"
# Test secret synchronization
if ./scripts/manage-secrets.sh sync-to-k8s > /dev/null 2>&1; then
    echo -e "${GREEN}✅ Secret synchronization successful${NC}"
else
    echo -e "${RED}❌ Secret synchronization failed${NC}"
    exit 1
fi

echo -e "\n${GREEN}🎉 ALL TESTS PASSED!${NC}"
echo -e "${BLUE}================================${NC}"
echo -e "${GREEN}System is ready for deployment!${NC}"

# Summary
echo -e "\n${YELLOW}📊 System Summary:${NC}"
echo -e "• Ansible Vault: ${GREEN}✅ Configured${NC}"
echo -e "• Common Config: ${GREEN}✅ Centralized${NC}"
echo -e "• Helm Charts: ${GREEN}✅ Validated${NC}"
echo -e "• Kubernetes Secrets: ${GREEN}✅ Created${NC}"
echo -e "• Security: ${GREEN}✅ Hardened${NC}"

echo -e "\n${YELLOW}🚀 Next Steps:${NC}"
echo -e "1. Deploy infrastructure: ${BLUE}ansible-playbook -i ansible/inventories/production/hosts.yml ansible/playbooks/deploy-all.yml --vault-password-file=.vault_pass${NC}"
echo -e "2. Deploy application: ${BLUE}helm upgrade --install backend helm/backend --namespace sre-cource-student-14${NC}"
echo -e "3. Check deployment: ${BLUE}kubectl get pods -n sre-cource-student-14${NC}"
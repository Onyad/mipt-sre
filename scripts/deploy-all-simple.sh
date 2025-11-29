#!/bin/bash

set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}🚀 DEPLOY ALL - Simple Version${NC}"

# Step 1: Deploy Infrastructure
echo -e "${YELLOW}📦 Step 1: Deploy Infrastructure (ETCD + PostgreSQL + HAProxy)${NC}"
if [ -f "ansible/inventories/production/hosts.yml" ]; then
    ansible-playbook -i ansible/inventories/production/hosts.yml ansible/playbooks/deploy-all.yml
    echo -e "${GREEN}✅ Infrastructure deployed${NC}"
else
    echo -e "${RED}❌ Inventory file not found${NC}"
    exit 1
fi

echo ""

# Step 2: Deploy API
echo -e "${YELLOW}📦 Step 2: Deploy API to Kubernetes${NC}"
if command -v helm &> /dev/null; then
    helm upgrade --install autobase-api ./helm/autobase-api \
        --namespace sre-cource-student-14 \
        --create-namespace \
        --timeout 5m
    echo -e "${GREEN}✅ API deployed${NC}"
else
    echo -e "${RED}❌ Helm not found${NC}"
    exit 1
fi

echo ""
echo -e "${GREEN}🎉 DEPLOYMENT COMPLETED!${NC}"
echo -e "${YELLOW}🔍 Check status:${NC}"
echo "kubectl get pods -n sre-cource-student-14"
echo "kubectl get svc -n sre-cource-student-14"
echo "kubectl get ingress -n sre-cource-student-14"

echo ""
echo -e "${YELLOW}🧪 Test API:${NC}"
echo "kubectl port-forward -n sre-cource-student-14 svc/autobase-api 8080:8080 &"
echo "curl http://localhost:8080/health"
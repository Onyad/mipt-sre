#!/bin/bash

set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}🚀 Deploying API to Kubernetes${NC}"

# Variables
NAMESPACE="sre-cource-student-14"
RELEASE_NAME="autobase-api"
CHART_PATH="./helm/autobase-api"

# Deploy with Helm
echo -e "${YELLOW}📦 Deploying to namespace: $NAMESPACE${NC}"
helm upgrade --install $RELEASE_NAME $CHART_PATH \
    --namespace $NAMESPACE \
    --create-namespace \
    --timeout 5m

echo -e "${GREEN}✅ Deployment completed!${NC}"
echo -e "${YELLOW}🔍 Check status:${NC}"
echo "kubectl get pods -n $NAMESPACE"
echo "kubectl get svc -n $NAMESPACE"
echo "kubectl get ingress -n $NAMESPACE"
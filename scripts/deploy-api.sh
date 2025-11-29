#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
COMMON_CONFIG_FILE="./config/common.yml"
CHART_PATH="./helm/autobase-api"

# Get namespace from config
NAMESPACE=$(yq '.application.namespace' $COMMON_CONFIG_FILE)
RELEASE_NAME="autobase-api"

echo -e "${GREEN}🚀 Deploying Autobase API to Kubernetes${NC}"
echo -e "${YELLOW}📦 Namespace: $NAMESPACE${NC}"
echo -e "${YELLOW}📦 Release: $RELEASE_NAME${NC}"

# Check if helm is installed
if ! command -v helm &> /dev/null; then
    echo -e "${RED}❌ Helm is not installed. Please install Helm first.${NC}"
    exit 1
fi

# Check if kubectl is installed
if ! command -v kubectl &> /dev/null; then
    echo -e "${RED}❌ kubectl is not installed. Please install kubectl first.${NC}"
    exit 1
fi

# Check if yq is installed
if ! command -v yq &> /dev/null; then
    echo -e "${RED}❌ yq is not installed. Please install yq first.${NC}"
    exit 1
fi

# Check current context
CURRENT_CONTEXT=$(kubectl config current-context)
echo -e "${YELLOW}🔍 Current kubectl context: $CURRENT_CONTEXT${NC}"

# Generate Helm values first
echo -e "${YELLOW}🔄 Generating Helm values from common configuration${NC}"
./scripts/generate-helm-values.sh

# Create namespace if it doesn't exist
echo -e "${YELLOW}📦 Creating namespace: $NAMESPACE${NC}"
kubectl create namespace $NAMESPACE --dry-run=client -o yaml | kubectl apply -f -

# Add hosts entry for local testing (optional)
echo -e "${YELLOW}🌐 Checking hosts entry for local testing${NC}"
INGRESS_HOST=$(yq '.application.ingress.host' $COMMON_CONFIG_FILE)
if ! grep -q "$INGRESS_HOST" /etc/hosts; then
    echo -e "${YELLOW}💡 Consider adding to /etc/hosts: 127.0.0.1 $INGRESS_HOST${NC}"
    echo -e "${YELLOW}   Or use the actual external IP when available${NC}"
else
    echo -e "${GREEN}✅ Hosts entry already exists${NC}"
fi

# Deploy the application
echo -e "${YELLOW}🚢 Deploying application with Helm${NC}"
helm upgrade --install $RELEASE_NAME $CHART_PATH \
    --namespace $NAMESPACE \
    --wait \
    --timeout 10m \
    --values $CHART_PATH/values.yaml

# Check deployment status
echo -e "${YELLOW}🔍 Checking deployment status${NC}"
kubectl get pods -n $NAMESPACE -l app.kubernetes.io/name=autobase-api

# Get ingress information
echo -e "${YELLOW}🌐 Getting ingress information${NC}"
kubectl get ingress $RELEASE_NAME -n $NAMESPACE

# Show how to test the API
echo -e "${YELLOW}🧪 Testing the API:${NC}"
echo -e "${GREEN}# Check pods:${NC}"
echo -e "kubectl get pods -n $NAMESPACE"
echo -e ""
echo -e "${GREEN}# Check services:${NC}"
echo -e "kubectl get svc -n $NAMESPACE"
echo -e ""
echo -e "${GREEN}# Check ingress:${NC}"
echo -e "kubectl get ingress -n $NAMESPACE"
echo -e ""
echo -e "${GREEN}# Test API health:${NC}"
echo -e "kubectl port-forward -n $NAMESPACE svc/\$(kubectl get svc -n $NAMESPACE -l app.kubernetes.io/name=autobase-api -o jsonpath='{.items[0].metadata.name}') 8080:8080 &"
echo -e "curl http://localhost:8080/health"
echo -e ""
echo -e "${GREEN}# Stop port-forward:${NC}"
echo -e "pkill -f 'kubectl port-forward'"

echo -e "${GREEN}🎉 Deployment completed successfully!${NC}"
echo -e "${YELLOW}💡 API is running in namespace: $NAMESPACE${NC}"
echo -e "${YELLOW}💡 Use 'kubectl get ingress -n $NAMESPACE' to get external access details${NC}"
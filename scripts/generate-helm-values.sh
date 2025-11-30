#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
COMMON_CONFIG_FILE="./config/common.yml"
HELM_VALUES_FILE="./helm/backend/values.yaml"

echo -e "${GREEN}🔄 Generating Helm values from common configuration${NC}"

# Check if yq is installed
if ! command -v yq &> /dev/null; then
    echo -e "${RED}❌ yq is not installed. Please install yq first.${NC}"
    echo -e "${YELLOW}💡 Install with: brew install yq (macOS) or wget https://github.com/mikefarah/yq/releases/latest/download/yq_linux_amd64 -O /usr/local/bin/yq${NC}"
    exit 1
fi

# Check if common config exists
if [ ! -f "$COMMON_CONFIG_FILE" ]; then
    echo -e "${RED}❌ Common config file not found: $COMMON_CONFIG_FILE${NC}"
    exit 1
fi

echo -e "${YELLOW}📖 Reading configuration from: $COMMON_CONFIG_FILE${NC}"

# Get namespace from config
NAMESPACE=$(yq '.application.namespace' $COMMON_CONFIG_FILE)
echo -e "${YELLOW}🎯 Using namespace: $NAMESPACE${NC}"

# Generate Helm values file
cat > "$HELM_VALUES_FILE" << EOF
# Helm values generated from common configuration
# Generated on: $(date)
# Source: $COMMON_CONFIG_FILE
# Namespace: $NAMESPACE

# ============================================
# APPLICATION SETTINGS
# ============================================
replicaCount: $(yq '.application.replicas' $COMMON_CONFIG_FILE)

image:
  repository: $(yq '.application.repository' $COMMON_CONFIG_FILE)
  pullPolicy: IfNotPresent
  tag: $(yq '.versions.api' $COMMON_CONFIG_FILE)

service:
  type: $(yq '.kubernetes.service.type' $COMMON_CONFIG_FILE)
  port: $(yq '.network.api_port' $COMMON_CONFIG_FILE)

ingress:
  enabled: $(yq '.application.ingress.enabled' $COMMON_CONFIG_FILE)
  className: $(yq '.application.ingress.class_name' $COMMON_CONFIG_FILE)
  host: $(yq '.application.ingress.host' $COMMON_CONFIG_FILE)

# ============================================
# DATABASE CONFIGURATION
# ============================================
database:
  host: $(yq '.database.connection.host' $COMMON_CONFIG_FILE)
  masterPort: $(yq '.database.connection.master_port' $COMMON_CONFIG_FILE)
  replicaPort: $(yq '.database.connection.replica_port' $COMMON_CONFIG_FILE)
  name: $(yq '.database.name' $COMMON_CONFIG_FILE)
  username: $(yq '.database.app_username' $COMMON_CONFIG_FILE)

# ============================================
# ENVIRONMENT VARIABLES
# ============================================
env:
$(yq '.application.env[] | "  - name: \(.name)\n    value: \"\(.value)\""' $COMMON_CONFIG_FILE)
  - name: ConnectionStrings__PgConnection
    valueFrom:
      secretKeyRef:
        name: mfti-backend-secrets
        key: database-connection-string

# ============================================
# SECRETS CONFIGURATION
# ============================================
# Примечание: пароли будут храниться в Kubernetes Secrets
# и передаваться в приложение через secretKeyRef
secrets:
  enabled: true
  secretName: "mfti-backend-secrets"
  data:
    # Connection string будет сгенерирована из переменных окружения
    database-host: $(yq '.database.connection.host' $COMMON_CONFIG_FILE)
    database-port: $(yq '.database.connection.master_port' $COMMON_CONFIG_FILE)
    database-name: $(yq '.database.name' $COMMON_CONFIG_FILE)
    database-username: $(yq '.database.app_username' $COMMON_CONFIG_FILE)
    # Пароль будет установлен вручную в Kubernetes Secret

# ============================================
# RESOURCES
# ============================================
resources:
  limits:
    cpu: $(yq '.resources.api.limits.cpu' $COMMON_CONFIG_FILE)
    memory: $(yq '.resources.api.limits.memory' $COMMON_CONFIG_FILE)
  requests:
    cpu: $(yq '.resources.api.requests.cpu' $COMMON_CONFIG_FILE)
    memory: $(yq '.resources.api.requests.memory' $COMMON_CONFIG_FILE)
EOF

echo -e "${GREEN}✅ Helm values generated successfully!${NC}"
echo -e "${GREEN}📁 Output file: $HELM_VALUES_FILE${NC}"
echo -e "${GREEN}🎯 Namespace: $NAMESPACE${NC}"

# Show preview
echo -e "${YELLOW}📋 Preview of generated values:${NC}"
echo "----------------------------------------"
head -20 "$HELM_VALUES_FILE"
echo "----------------------------------------"
echo -e "${YELLOW}💡 To deploy to namespace $NAMESPACE, run:${NC}"
echo -e "${GREEN}   ./scripts/deploy-api.sh${NC}"
echo -e "${YELLOW}💡 To check deployment:${NC}"
echo -e "${GREEN}   kubectl get pods -n $NAMESPACE${NC}"
#!/bin/bash

# MFTI Autobase - Application Deployment Script
# This script deploys the Autobase API application to Kubernetes using Helm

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
HELM_DIR="$PROJECT_DIR/helm/autobase-api"
VALUES_FILE="$HELM_DIR/values.yaml"
NAMESPACE="autobase"
RELEASE_NAME="autobase-api"

# Default values
DRY_RUN=false
WAIT=true
TIMEOUT=600
VALUES_OVERRIDE=""

# Logging functions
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

# Show usage
usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Deploy the Autobase API application to Kubernetes using Helm.

OPTIONS:
    -n, --namespace NAMESPACE    Kubernetes namespace (default: autobase)
    -r, --release RELEASE        Helm release name (default: autobase-api)
    -f, --values FILE            Override values file
    -d, --dry-run                Show what would be deployed without actually deploying
    --no-wait                    Don't wait for deployment to complete
    -t, --timeout SECONDS        Deployment timeout in seconds (default: 600)
    -h, --help                   Show this help message

EXAMPLES:
    $0                                          # Deploy with default settings
    $0 -n production -r autobase-prod          # Deploy to production namespace
    $0 -f values-production.yaml               # Deploy with production values
    $0 --dry-run                               # Show what would be deployed
    $0 --no-wait                               # Deploy without waiting
EOF
}

# Parse command line arguments
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -n|--namespace)
                NAMESPACE="$2"
                shift 2
                ;;
            -r|--release)
                RELEASE_NAME="$2"
                shift 2
                ;;
            -f|--values)
                VALUES_OVERRIDE="$2"
                shift 2
                ;;
            -d|--dry-run)
                DRY_RUN=true
                shift
                ;;
            --no-wait)
                WAIT=false
                shift
                ;;
            -t|--timeout)
                TIMEOUT="$2"
                shift 2
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                error "Unknown option: $1"
                ;;
        esac
    done
}

# Check prerequisites
check_prerequisites() {
    log "Checking prerequisites..."
    
    # Check if kubectl is installed
    if ! command -v kubectl &> /dev/null; then
        error "kubectl is not installed. Please install kubectl 1.24+"
    fi
    
    # Check kubectl version
    KUBECTL_VERSION=$(kubectl version --client --short 2>/dev/null | cut -d' ' -f3 || echo "unknown")
    log "Found kubectl version: $KUBECTL_VERSION"
    
    # Check if Helm is installed
    if ! command -v helm &> /dev/null; then
        error "Helm is not installed. Please install Helm 3.8+"
    fi
    
    # Check Helm version
    HELM_VERSION=$(helm version --short 2>/dev/null | cut -d' ' -f2 || echo "unknown")
    log "Found Helm version: $HELM_VERSION"
    
    # Check if Kubernetes cluster is accessible
    if ! kubectl cluster-info &> /dev/null; then
        error "Cannot connect to Kubernetes cluster. Check kubeconfig."
    fi
    
    # Check if values file exists
    if [[ ! -f "$VALUES_FILE" ]]; then
        error "Values file not found: $VALUES_FILE"
    fi
    
    # Check if values override file exists (if specified)
    if [[ -n "$VALUES_OVERRIDE" && ! -f "$VALUES_OVERRIDE" ]]; then
        error "Values override file not found: $VALUES_OVERRIDE"
    fi
    
    success "Prerequisites check passed"
}

# Validate Kubernetes cluster
validate_cluster() {
    log "Validating Kubernetes cluster..."
    
    # Check cluster nodes
    NODE_COUNT=$(kubectl get nodes --no-headers | wc -l)
    log "Found $NODE_COUNT nodes in the cluster"
    
    if [[ $NODE_COUNT -eq 0 ]]; then
        error "No nodes found in the cluster"
    fi
    
    # Check if ingress controller is available
    if ! kubectl get ingressclass --no-headers | grep -q "nginx"; then
        warning "No nginx ingress controller found. Ingress may not work properly."
    fi
    
    # Check available resources
    AVAILABLE_CPU=$(kubectl top nodes --no-headers 2>/dev/null | awk '{sum+=$2} END {print sum}' || echo "unknown")
    AVAILABLE_MEMORY=$(kubectl top nodes --no-headers 2>/dev/null | awk '{sum+=$3} END {print sum}' || echo "unknown")
    log "Available cluster resources: CPU=${AVAILABLE_CPU}, Memory=${AVAILABLE_MEMORY}"
    
    success "Kubernetes cluster validation completed"
}

# Create namespace if it doesn't exist
create_namespace() {
    log "Creating namespace: $NAMESPACE"
    
    if ! kubectl get namespace "$NAMESPACE" &> /dev/null; then
        kubectl create namespace "$NAMESPACE"
        success "Namespace $NAMESPACE created"
    else
        log "Namespace $NAMESPACE already exists"
    fi
}

# Validate Helm chart
validate_helm_chart() {
    log "Validating Helm chart..."
    
    cd "$HELM_DIR"
    
    # Check if Chart.yaml exists
    if [[ ! -f "Chart.yaml" ]]; then
        error "Chart.yaml not found in $HELM_DIR"
    fi
    
    # Lint the chart
    if ! helm lint . &> /dev/null; then
        error "Helm chart lint failed"
    fi
    
    # Template validation
    if ! helm template . --namespace "$NAMESPACE" &> /dev/null; then
        error "Helm chart template validation failed"
    fi
    
    success "Helm chart validation passed"
}

# Deploy application
deploy_application() {
    log "Deploying application..."
    
    cd "$HELM_DIR"
    
    # Build Helm command
    HELM_CMD="helm upgrade --install $RELEASE_NAME . --namespace $NAMESPACE"
    
    # Add values file
    HELM_CMD="$HELM_CMD --values $VALUES_FILE"
    
    # Add values override if specified
    if [[ -n "$VALUES_OVERRIDE" ]]; then
        HELM_CMD="$HELM_CMD --values $VALUES_OVERRIDE"
    fi
    
    # Add dry-run flag if specified
    if [[ "$DRY_RUN" == "true" ]]; then
        HELM_CMD="$HELM_CMD --dry-run"
        log "Performing dry-run deployment..."
    fi
    
    # Add wait flag if specified
    if [[ "$WAIT" == "true" ]]; then
        HELM_CMD="$HELM_CMD --wait --timeout ${TIMEOUT}s"
    fi
    
    # Add atomic flag for better error handling
    HELM_CMD="$HELM_CMD --atomic"
    
    log "Executing: $HELM_CMD"
    
    # Execute Helm command
    eval "$HELM_CMD"
    
    if [[ "$DRY_RUN" == "false" ]]; then
        success "Application deployed successfully"
    else
        success "Dry-run completed successfully"
    fi
}

# Verify deployment
verify_deployment() {
    if [[ "$DRY_RUN" == "true" ]]; then
        log "Skipping deployment verification (dry-run mode)"
        return
    fi
    
    log "Verifying deployment..."
    
    # Wait a bit for resources to be created
    sleep 10
    
    # Check deployment status
    if ! kubectl get deployment "$RELEASE_NAME" -n "$NAMESPACE" &> /dev/null; then
        error "Deployment not found"
    fi
    
    # Check pods
    POD_COUNT=$(kubectl get pods -n "$NAMESPACE" -l "app.kubernetes.io/name=autobase-api" --no-headers | wc -l)
    READY_PODS=$(kubectl get pods -n "$NAMESPACE" -l "app.kubernetes.io/name=autobase-api" --no-headers | grep -c "Running" || echo "0")
    
    log "Found $POD_COUNT pods, $READY_PODS ready"
    
    if [[ $READY_PODS -eq 0 ]]; then
        error "No pods are ready"
    fi
    
    # Check services
    if ! kubectl get service "$RELEASE_NAME" -n "$NAMESPACE" &> /dev/null; then
        error "Service not found"
    fi
    
    # Check ingress if enabled
    if kubectl get ingress "$RELEASE_NAME" -n "$NAMESPACE" &> /dev/null; then
        log "Ingress found"
        INGRESS_HOST=$(kubectl get ingress "$RELEASE_NAME" -n "$NAMESPACE" -o jsonpath='{.spec.rules[0].host}' 2>/dev/null || echo "unknown")
        log "Ingress host: $INGRESS_HOST"
    fi
    
    success "Deployment verification completed"
}

# Show deployment information
show_deployment_info() {
    if [[ "$DRY_RUN" == "true" ]]; then
        log "Skipping deployment information (dry-run mode)"
        return
    fi
    
    log "Deployment Information:"
    echo "====================="
    echo "Namespace: $NAMESPACE"
    echo "Release: $RELEASE_NAME"
    echo ""
    
    # Show services
    echo "Services:"
    kubectl get services -n "$NAMESPACE" -l "app.kubernetes.io/name=autobase-api" -o wide
    echo ""
    
    # Show pods
    echo "Pods:"
    kubectl get pods -n "$NAMESPACE" -l "app.kubernetes.io/name=autobase-api" -o wide
    echo ""
    
    # Show ingress if available
    if kubectl get ingress "$RELEASE_NAME" -n "$NAMESPACE" &> /dev/null; then
        echo "Ingress:"
        kubectl get ingress "$RELEASE_NAME" -n "$NAMESPACE" -o wide
        echo ""
        
        INGRESS_HOST=$(kubectl get ingress "$RELEASE_NAME" -n "$NAMESPACE" -o jsonpath='{.spec.rules[0].host}' 2>/dev/null || echo "unknown")
        if [[ "$INGRESS_HOST" != "unknown" ]]; then
            echo "Application URL: http://$INGRESS_HOST"
            echo "Health Check: http://$INGRESS_HOST/health"
            echo "Metrics: http://$INGRESS_HOST/metrics"
        fi
    fi
    
    echo ""
    echo "Useful commands:"
    echo "kubectl logs -n $NAMESPACE deployment/$RELEASE_NAME"
    echo "kubectl port-forward -n $NAMESPACE deployment/$RELEASE_NAME 8080:8080"
    echo "helm uninstall $RELEASE_NAME -n $NAMESPACE"
}

# Generate deployment report
generate_report() {
    if [[ "$DRY_RUN" == "true" ]]; then
        log "Skipping report generation (dry-run mode)"
        return
    fi
    
    REPORT_FILE="$PROJECT_DIR/app-deployment-report-$(date +%Y%m%d-%H%M%S).txt"
    
    {
        echo "MFTI Autobase Application Deployment Report"
        echo "==========================================="
        echo "Deployment Date: $(date)"
        echo "Namespace: $NAMESPACE"
        echo "Release: $RELEASE_NAME"
        echo ""
        echo "Deployment Status:"
        kubectl get deployment "$RELEASE_NAME" -n "$NAMESPACE"
        echo ""
        echo "Pods:"
        kubectl get pods -n "$NAMESPACE" -l "app.kubernetes.io/name=autobase-api"
        echo ""
        echo "Services:"
        kubectl get services -n "$NAMESPACE" -l "app.kubernetes.io/name=autobase-api"
        echo ""
        echo "Events (last 10):"
        kubectl get events -n "$NAMESPACE" --sort-by='.lastTimestamp' | tail -10
    } > "$REPORT_FILE"
    
    success "Deployment report generated: $REPORT_FILE"
}

# Main execution
main() {
    log "Starting MFTI Autobase application deployment..."
    
    parse_args "$@"
    check_prerequisites
    validate_cluster
    create_namespace
    validate_helm_chart
    deploy_application
    verify_deployment
    show_deployment_info
    generate_report
    
    success "Application deployment completed successfully!"
}

# Handle script interruption
trap 'error "Script interrupted by user"' INT

# Run main function with all arguments
main "$@"
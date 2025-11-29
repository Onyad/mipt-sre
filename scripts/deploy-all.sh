#!/bin/bash

# MFTI Autobase - Complete Deployment Script
# This script deploys the complete infrastructure and application

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
INFRA_SCRIPT="$SCRIPT_DIR/deploy-infrastructure.sh"
APP_SCRIPT="$SCRIPT_DIR/deploy-application.sh"

# Default values
DEPLOY_INFRA=true
DEPLOY_APP=true
SKIP_VALIDATION=false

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

info() {
    echo -e "${CYAN}[INFO]${NC} $1"
}

# Show usage
usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Deploy the complete MFTI Autobase infrastructure and application.

OPTIONS:
    --skip-infra                Skip infrastructure deployment
    --skip-app                  Skip application deployment
    --skip-validation           Skip post-deployment validation
    -h, --help                  Show this help message

EXAMPLES:
    $0                          # Deploy everything (infrastructure + application)
    $0 --skip-infra             # Deploy only application (infrastructure must exist)
    $0 --skip-app               # Deploy only infrastructure
    $0 --skip-validation        # Deploy without validation checks
EOF
}

# Parse command line arguments
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --skip-infra)
                DEPLOY_INFRA=false
                shift
                ;;
            --skip-app)
                DEPLOY_APP=false
                shift
                ;;
            --skip-validation)
                SKIP_VALIDATION=true
                shift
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

# Show deployment banner
show_banner() {
    echo -e "${CYAN}"
    cat << "EOF"
 ____  _ _            ____             _       
|  _ \(_) |_ ___ _ __/ ___|  ___  _ __| |_ ___ 
| |_) | | __/ _ \ '__\___ \ / _ \| '__| __/ __|
|  _ <| | ||  __/ |   ___) | (_) | |  | |_\__ \
|_| \_\_|\__\___|_|  |____/ \___/|_|   \__|___/

    Production-Ready PostgreSQL HA Cluster + API Deployment
EOF
    echo -e "${NC}"
    echo ""
}

# Check if we should deploy infrastructure
should_deploy_infra() {
    if [[ "$DEPLOY_INFRA" == "true" ]]; then
        return 0
    else
        return 1
    fi
}

# Check if we should deploy application
should_deploy_app() {
    if [[ "$DEPLOY_APP" == "true" ]]; then
        return 0
    else
        return 1
    fi
}

# Validate prerequisites for complete deployment
validate_prerequisites() {
    log "Validating prerequisites for complete deployment..."
    
    # Check if infrastructure script exists
    if [[ ! -f "$INFRA_SCRIPT" ]]; then
        error "Infrastructure deployment script not found: $INFRA_SCRIPT"
    fi
    
    # Check if application script exists
    if [[ ! -f "$APP_SCRIPT" ]]; then
        error "Application deployment script not found: $APP_SCRIPT"
    fi
    
    # Make scripts executable
    chmod +x "$INFRA_SCRIPT" "$APP_SCRIPT"
    
    # If we're deploying both, check that infrastructure will exist for app
    if should_deploy_infra && should_deploy_app; then
        log "Both infrastructure and application will be deployed"
    elif should_deploy_app && ! should_deploy_infra; then
        log "Application deployment only - infrastructure must already exist"
        # We could add validation here to check if infrastructure exists
    elif should_deploy_infra && ! should_deploy_app; then
        log "Infrastructure deployment only"
    else
        error "Nothing to deploy! Use --help to see options."
    fi
    
    success "Prerequisites validation completed"
}

# Deploy infrastructure
deploy_infrastructure() {
    if ! should_deploy_infra; then
        log "Skipping infrastructure deployment"
        return
    fi
    
    log "Starting infrastructure deployment..."
    echo ""
    
    # Run infrastructure deployment script
    if "$INFRA_SCRIPT"; then
        success "Infrastructure deployment completed successfully"
    else
        error "Infrastructure deployment failed"
    fi
    
    echo ""
}

# Deploy application
deploy_application() {
    if ! should_deploy_app; then
        log "Skipping application deployment"
        return
    fi
    
    log "Starting application deployment..."
    echo ""
    
    # Run application deployment script
    if "$APP_SCRIPT"; then
        success "Application deployment completed successfully"
    else
        error "Application deployment failed"
    fi
    
    echo ""
}

# Validate complete deployment
validate_complete_deployment() {
    if [[ "$SKIP_VALIDATION" == "true" ]]; then
        log "Skipping complete deployment validation"
        return
    fi
    
    log "Validating complete deployment..."
    
    # Get HAProxy host from inventory if infrastructure was deployed
    if should_deploy_infra; then
        INVENTORY_FILE="$PROJECT_DIR/ansible/inventories/production/hosts.yml"
        if [[ -f "$INVENTORY_FILE" ]]; then
            HAPROXY_HOST=$(ansible-inventory -i "$INVENTORY_FILE" --host haproxy-1 | jq -r '.ansible_host' 2>/dev/null || echo "unknown")
            if [[ "$HAPROXY_HOST" != "unknown" ]]; then
                log "HAProxy host: $HAPROXY_HOST"
                log "Database endpoints:"
                log "  Read-Write: postgresql://user:pass@$HAPROXY_HOST:5000/autobase"
                log "  Read-Only:  postgresql://user:pass@$HAPROXY_HOST:5001/autobase"
                log "  Statistics: http://$HAPROXY_HOST:8404/stats"
            fi
        fi
    fi
    
    # Validate application deployment if it was deployed
    if should_deploy_app; then
        NAMESPACE="autobase"
        RELEASE_NAME="autobase-api"
        
        if kubectl get deployment "$RELEASE_NAME" -n "$NAMESPACE" &> /dev/null; then
            READY_REPLICAS=$(kubectl get deployment "$RELEASE_NAME" -n "$NAMESPACE" -o jsonpath='{.status.readyReplicas}' || echo "0")
            TOTAL_REPLICAS=$(kubectl get deployment "$RELEASE_NAME" -n "$NAMESPACE" -o jsonpath='{.spec.replicas}' || echo "0")
            
            log "Application deployment status: $READY_REPLICAS/$TOTAL_REPLICAS replicas ready"
            
            if [[ "$READY_REPLICAS" == "$TOTAL_REPLICAS" && "$READY_REPLICAS" -gt 0 ]]; then
                success "Application is fully ready"
            else
                warning "Application may not be fully ready yet"
            fi
            
            # Show application URL if ingress is available
            if kubectl get ingress "$RELEASE_NAME" -n "$NAMESPACE" &> /dev/null; then
                INGRESS_HOST=$(kubectl get ingress "$RELEASE_NAME" -n "$NAMESPACE" -o jsonpath='{.spec.rules[0].host}' 2>/dev/null || echo "unknown")
                if [[ "$INGRESS_HOST" != "unknown" ]]; then
                    log "Application URL: http://$INGRESS_HOST"
                    log "Health Check: http://$INGRESS_HOST/health"
                fi
            fi
        else
            warning "Application deployment not found or not ready"
        fi
    fi
    
    success "Complete deployment validation finished"
}

# Show final summary
show_final_summary() {
    log "Generating final deployment summary..."
    echo ""
    
    echo -e "${CYAN}=== MFTI Autobase Deployment Summary ===${NC}"
    echo ""
    
    echo "Deployment Components:"
    if should_deploy_infra; then
        echo "  ✅ Infrastructure (ETCD, PostgreSQL + Patroni, HAProxy)"
    else
        echo "  ⏭️  Infrastructure (skipped)"
    fi
    
    if should_deploy_app; then
        echo "  ✅ Application (Kubernetes + Helm)"
    else
        echo "  ⏭️  Application (skipped)"
    fi
    echo ""
    
    echo "Next Steps:"
    echo "1. Update your application configuration with database credentials"
    echo "2. Test database connectivity through HAProxy"
    echo "3. Configure monitoring and alerting"
    echo "4. Set up backup procedures"
    echo "5. Review security configurations"
    echo ""
    
    if should_deploy_infra; then
        echo "Infrastructure Management:"
        echo "  - Check HAProxy stats: http://<haproxy-ip>:8404/stats"
        echo "  - Monitor Patroni: http://<postgres-ip>:8008/cluster"
        echo "  - ETCD health: etcdctl endpoint health"
        echo ""
    fi
    
    if should_deploy_app; then
        echo "Application Management:"
        echo "  - Check pod status: kubectl get pods -n autobase"
        echo "  - View logs: kubectl logs -n autobase deployment/autobase-api"
        echo "  - Scale deployment: kubectl scale deployment autobase-api --replicas=N -n autobase"
        echo ""
    fi
    
    echo "Useful Commands:"
    echo "  - Redeploy infrastructure: $INFRA_SCRIPT"
    echo "  - Redeploy application: $APP_SCRIPT"
    echo "  - Complete redeploy: $0"
    echo ""
    
    echo "Documentation: See docs/README.md for detailed information"
    echo ""
    
    success "Deployment summary completed"
}

# Generate final report
generate_final_report() {
    REPORT_FILE="$PROJECT_DIR/complete-deployment-report-$(date +%Y%m%d-%H%M%S).txt"
    
    {
        echo "MFTI Autobase Complete Deployment Report"
        echo "======================================="
        echo "Deployment Date: $(date)"
        echo "Deployment Type: Complete"
        echo ""
        echo "Components Deployed:"
        if should_deploy_infra; then
            echo "  - ETCD Cluster (3 nodes)"
            echo "  - PostgreSQL + Patroni (3 nodes)"
            echo "  - HAProxy (1 node)"
        fi
        if should_deploy_app; then
            echo "  - Autobase API (Kubernetes)"
        fi
        echo ""
        echo "Deployment Status: SUCCESS"
        echo ""
        echo "Generated by: $0"
    } > "$REPORT_FILE"
    
    success "Final deployment report generated: $REPORT_FILE"
}

# Main execution
main() {
    parse_args "$@"
    show_banner
    validate_prerequisites
    
    if should_deploy_infra; then
        deploy_infrastructure
    fi
    
    if should_deploy_app; then
        deploy_application
    fi
    
    validate_complete_deployment
    show_final_summary
    generate_final_report
    
    echo ""
    success "🎉 Complete MFTI Autobase deployment finished successfully!"
    info "Please review the summary above for next steps."
}

# Handle script interruption
trap 'error "Script interrupted by user"' INT

# Run main function with all arguments
main "$@"
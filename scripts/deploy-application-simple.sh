#!/bin/bash
set -e

echo "🚀 Deploying Application to Kubernetes (Simple Version)"

# Deploy API application using Helm
helm upgrade --install backend ./helm/backend \
    --namespace sre-cource-student-14

helm upgrade --install blackbox-exporter ./helm/blackbox-exporter \
    --namespace sre-cource-student-14

echo "✅ Application deployed successfully!"
echo ""
echo "🔍 Check deployment:"
echo "kubectl get pods -n sre-cource-student-14"
echo "kubectl get svc -n sre-cource-student-14"
echo "kubectl get ingress -n sre-cource-student-14"
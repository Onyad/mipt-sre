#!/bin/bash
set -e

echo "🚀 Deploying Application to Kubernetes (Simple Version)"

# Deploy API application using Helm
helm upgrade --install autobase-api ./helm/autobase-api \
    --namespace sre-cource-student-14 \
    --create-namespace

echo "✅ Application deployed successfully!"
echo ""
echo "🔍 Check deployment:"
echo "kubectl get pods -n sre-cource-student-14"
echo "kubectl get svc -n sre-cource-student-14"
echo "kubectl get ingress -n sre-cource-student-14"
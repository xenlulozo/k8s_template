#!/bin/bash
# ============================================
# DEPLOY DEMO APP (khong can Jenkins)
# ============================================
# Script nay deploy app TRUC TIEP len K8s (khong qua Jenkins).
# Dung de test nhanh hoac khi chua setup Jenkins.
#
# CHAY:
#   bash scripts/deploy-demo-app.sh beta      # Deploy beta
#   bash scripts/deploy-demo-app.sh staging   # Deploy staging
#   bash scripts/deploy-demo-app.sh prod      # Deploy prod

set -e

ENV=${1:-beta}
IMAGE_TAG=${2:-"1.0.0"}
RELEASE_NAME="demo-app"

echo "╔══════════════════════════════════════╗"
echo "║  Deploy demo-app to: ${ENV}          ║"
echo "╚══════════════════════════════════════╝"

# Validate env
if [[ "$ENV" != "beta" && "$ENV" != "staging" && "$ENV" != "prod" ]]; then
    echo "ERROR: Environment phai la: beta, staging, hoac prod"
    echo "Usage: $0 <beta|staging|prod> [image-tag]"
    exit 1
fi

NAMESPACE="demo-app-${ENV}"
VALUES_FILE="helm/env-values/${ENV}.yaml"

# Kiem tra file values ton tai
if [ ! -f "$VALUES_FILE" ]; then
    echo "ERROR: Khong tim thay $VALUES_FILE"
    exit 1
fi

# Build Docker image (neu dung Minikube)
echo ""
echo "=== Build Docker image ==="
eval $(minikube docker-env 2>/dev/null) || true
docker build -t demo-app:${IMAGE_TAG} ./app/
echo ""

# Tao namespace
echo "=== Tao namespace: ${NAMESPACE} ==="
kubectl create namespace ${NAMESPACE} --dry-run=client -o yaml | kubectl apply -f -
echo ""

# Deploy bang Helm
echo "=== Deploy bang Helm ==="
helm upgrade --install ${RELEASE_NAME} ./helm/demo-app \
    --namespace ${NAMESPACE} \
    --values ${VALUES_FILE} \
    --set image.repository=demo-app \
    --set image.tag=${IMAGE_TAG} \
    --set image.pullPolicy=Never \
    --wait \
    --timeout 120s

echo ""
echo "=== Ket qua ==="
kubectl get pods -n ${NAMESPACE}
echo ""

echo "=== Truy cap ==="
echo "Port forward: kubectl port-forward svc/${RELEASE_NAME} 8080:80 -n ${NAMESPACE}"
echo "Then open:    http://localhost:8080"
echo ""
echo "Done! App dang chay o namespace: ${NAMESPACE}"

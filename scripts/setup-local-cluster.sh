#!/bin/bash
# ============================================
# SETUP LOCAL K8s CLUSTER + JENKINS
# ============================================
# Script nay tao moi thu tu dau:
# 1. Khoi dong Minikube (K8s local)
# 2. Enable addons can thiet
# 3. Cai Jenkins bang Helm (recommended)
# 4. Tao namespaces cho 3 env
# 5. Output thong tin truy cap
#
# CHAY: bash scripts/setup-local-cluster.sh
# YEU CAU: minikube, kubectl, helm da cai san

set -e

echo "╔══════════════════════════════════════╗"
echo "║  K8s + Jenkins Local Setup           ║"
echo "╚══════════════════════════════════════╝"
echo ""

# ===== BUOC 1: Khoi dong Minikube =====
echo "=== [1/6] Khoi dong Minikube ==="
if minikube status | grep -q "Running"; then
    echo "Minikube da chay san."
else
    minikube start \
        --cpus=4 \
        --memory=4096 \
        --disk-size=30g \
        --driver=docker \
        --kubernetes-version=v1.28.0
fi
echo ""

# ===== BUOC 2: Enable addons =====
echo "=== [2/6] Enable Minikube addons ==="
minikube addons enable ingress
minikube addons enable metrics-server
minikube addons enable storage-provisioner
echo ""

# ===== BUOC 3: Tao namespaces =====
echo "=== [3/6] Tao namespaces ==="
kubectl create namespace jenkins --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace demo-app-beta --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace demo-app-staging --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace demo-app-prod --dry-run=client -o yaml | kubectl apply -f -
echo "Namespaces created:"
kubectl get namespaces | grep -E "jenkins|demo-app"
echo ""

# ===== BUOC 4: Cai Jenkins bang Helm =====
echo "=== [4/6] Cai dat Jenkins ==="
helm repo add jenkins https://charts.jenkins.io 2>/dev/null || true
helm repo update

# Cai Jenkins voi custom values
helm upgrade --install jenkins jenkins/jenkins \
    --namespace jenkins \
    --values "$(dirname "$0")/jenkins-helm-values.yaml" \
    --wait \
    --timeout 600s

echo "Jenkins installed!"
echo ""

# ===== BUOC 5: Cho Jenkins ready =====
echo "=== [5/6] Cho Jenkins khoi dong ==="
kubectl rollout status deployment/jenkins -n jenkins --timeout=300s
echo ""

# ===== BUOC 6: Output thong tin =====
echo "=== [6/6] Thong tin truy cap ==="
echo ""
echo "╔══════════════════════════════════════════════════╗"
echo "║  JENKINS DA SAN SANG!                           ║"
echo "╠══════════════════════════════════════════════════╣"
echo "║                                                  ║"
echo "║  Truy cap Jenkins:                               ║"
echo "║  kubectl port-forward svc/jenkins 8080:8080 -n jenkins"
echo "║  → http://localhost:8080                         ║"
echo "║                                                  ║"

# Lay admin password
JENKINS_PASS=$(kubectl exec -it svc/jenkins -n jenkins -- cat /run/secrets/additional/chart-admin-password 2>/dev/null || \
               kubectl get secret jenkins -n jenkins -o jsonpath="{.data.jenkins-admin-password}" | base64 -d)

echo "║  Username: admin                                 ║"
echo "║  Password: ${JENKINS_PASS}                       ║"
echo "║                                                  ║"
echo "╠══════════════════════════════════════════════════╣"
echo "║  Minikube IP: $(minikube ip)                     ║"
echo "║                                                  ║"
echo "║  Namespaces:                                     ║"
echo "║  - jenkins          (Jenkins master + agents)    ║"
echo "║  - demo-app-beta    (Beta environment)           ║"
echo "║  - demo-app-staging (Staging environment)        ║"
echo "║  - demo-app-prod    (Production environment)     ║"
echo "╚══════════════════════════════════════════════════╝"
echo ""
echo "BUOC TIEP THEO:"
echo "  1. kubectl port-forward svc/jenkins 8080:8080 -n jenkins"
echo "  2. Mo http://localhost:8080"
echo "  3. Dang nhap voi admin / ${JENKINS_PASS}"
echo "  4. Tao Pipeline job, tro den Git repo chua Jenkinsfile"
echo ""

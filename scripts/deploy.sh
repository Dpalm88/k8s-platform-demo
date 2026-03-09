#!/bin/bash
# deploy.sh — deploys the full platform-demo stack to a local minikube cluster
# Usage: ./scripts/deploy.sh

set -e  # Exit on any error

echo "================================================"
echo "  k8s-platform-demo — Deployment Script"
echo "================================================"

# Check prerequisites
echo ""
echo "[1/6] Checking prerequisites..."
command -v kubectl >/dev/null 2>&1 || { echo "ERROR: kubectl not found. Install it first."; exit 1; }
command -v minikube >/dev/null 2>&1 || { echo "ERROR: minikube not found. Install it first."; exit 1; }

# Check minikube is running
if ! minikube status | grep -q "Running"; then
  echo "Starting minikube..."
  minikube start --cpus=4 --memory=4096
fi

# Enable metrics-server for HPA
echo ""
echo "[2/6] Enabling metrics-server addon (required for HPA)..."
minikube addons enable metrics-server

# Point Docker to minikube's registry so we can build locally
echo ""
echo "[3/6] Pointing Docker to minikube's internal registry..."
eval $(minikube docker-env)

# Build the image inside minikube
echo ""
echo "[4/6] Building Docker image..."
docker build -t k8s-platform-demo:1.0.0 ./app/

# Update deployment to use local image
# (imagePullPolicy: Never tells K8s to use local image, not pull from registry)
echo ""
echo "[5/6] Patching deployment for local image..."
sed -i 's|your-dockerhub-username/k8s-platform-demo:1.0.0|k8s-platform-demo:1.0.0|g' k8s/base/deployment.yaml

# Apply all manifests in order
echo ""
echo "[6/6] Applying Kubernetes manifests..."
kubectl apply -f k8s/base/namespace.yaml
kubectl apply -f k8s/base/configmap.yaml
kubectl apply -f k8s/base/secret.yaml
kubectl apply -f k8s/base/rbac.yaml
kubectl apply -f k8s/base/deployment.yaml
kubectl apply -f k8s/base/service.yaml
kubectl apply -f k8s/base/hpa.yaml
kubectl apply -f k8s/base/networkpolicy.yaml

# Wait for rollout
echo ""
echo "Waiting for deployment to become ready..."
kubectl rollout status deployment/platform-demo -n platform-demo --timeout=120s

# Print status
echo ""
echo "================================================"
echo "  Deployment Complete!"
echo "================================================"
echo ""
kubectl get pods -n platform-demo
echo ""
kubectl get svc -n platform-demo
echo ""
echo "To access the app:"
echo "  kubectl port-forward svc/platform-demo-service 8080:80 -n platform-demo"
echo "  Then visit: http://localhost:8080"
echo ""
echo "To watch HPA scaling:"
echo "  kubectl get hpa -n platform-demo -w"

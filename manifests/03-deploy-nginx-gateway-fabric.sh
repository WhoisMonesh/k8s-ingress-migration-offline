#!/bin/bash
# 03-deploy-nginx-gateway-fabric.sh - Deploy NGINX Gateway Fabric (alternative)

set -e

NAMESPACE="nginx-gateway"
RELEASE_NAME="nginx-gateway"
CHART_VERSION="2.5.0"

echo "=== Deploying NGINX Gateway Fabric ==="
echo "Namespace: ${NAMESPACE}"
echo "Chart Version: ${CHART_VERSION}"
echo ""

# Check prerequisites
if ! kubectl get crd gatewayclasses.gateway.networking.k8s.io &> /dev/null; then
  echo "ERROR: Gateway API CRDs not installed."
  echo "  Run ./manifests/01-install-gateway-crds.sh first."
  exit 1
fi

# Create namespace if not exists
if ! kubectl get ns "${NAMESPACE}" &> /dev/null; then
  echo "Creating namespace: ${NAMESPACE}"
  kubectl create namespace "${NAMESPACE}"
fi

# Add Helm repo if not present
echo "Checking Helm repos..."
if ! helm repo list | grep -q "nginx"; then
  echo "Adding NGINX Helm repo..."
  helm repo add nginx https://helm.nginx.com/stable/nginx-gateway-fabric
fi

helm repo update

# Check if already installed
if helm list -n "${NAMESPACE}" | grep -q "${RELEASE_NAME}"; then
  echo "NGINX Gateway Fabric already installed. Upgrading..."
  helm upgrade "${RELEASE_NAME}" nginx/nginx-gateway-fabric \
    -n "${NAMESPACE}" \
    --wait \
    --timeout 10m
else
  echo "Installing NGINX Gateway Fabric..."
  helm install "${RELEASE_NAME}" nginx/nginx-gateway-fabric \
    -n "${NAMESPACE}" \
    --wait \
    --timeout 10m
fi

echo ""
echo "Waiting for NGINX Gateway Fabric to be ready..."
kubectl wait --for=condition=ready pods -n "${NAMESPACE}" -l app.kubernetes.io/name=nginx-gateway-fabric --timeout=300s

echo ""
echo "Verifying deployment..."
kubectl get pods -n "${NAMESPACE}"

echo ""
echo "Checking GatewayClass..."
kubectl get gatewayclass

echo ""
echo "=== NGINX Gateway Fabric Deployed Successfully ==="
echo ""
echo "NOTE: If you have Ingress NGINX already installed, ensure they don't conflict."
echo ""
echo "Next steps:"
echo "  1. Create a Gateway resource referencing nginx-gateway"
echo "  2. Create HTTPRoutes"
echo "  3. Test with sample application"
echo ""
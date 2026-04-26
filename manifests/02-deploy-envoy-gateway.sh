#!/bin/bash
# 02-deploy-envoy-gateway.sh - Deploy Envoy Gateway controller

set -e

NAMESPACE="gateway-system"
RELEASE_NAME="envoy-gateway"
CHART_VERSION="1.8.0"

echo "=== Deploying Envoy Gateway ==="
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
if ! helm repo list | grep -q "envoy-gateway"; then
  echo "Adding Envoy Gateway Helm repo..."
  helm repo add envoy-gateway https://dl.github.com/kubernetes/envoy-gateway/charts
fi

helm repo update

# Check if already installed
if helm list -n "${NAMESPACE}" | grep -q "${RELEASE_NAME}"; then
  echo "Envoy Gateway already installed. Upgrading..."
  helm upgrade "${RELEASE_NAME}" envoy-gateway/envoy-gateway \
    -n "${NAMESPACE}" \
    --wait \
    --timeout 10m
else
  echo "Installing Envoy Gateway..."
  helm install "${RELEASE_NAME}" envoy-gateway/envoy-gateway \
    -n "${NAMESPACE}" \
    --wait \
    --timeout 10m
fi

echo ""
echo "Waiting for Envoy Gateway to be ready..."
kubectl wait --for=condition=ready pods -n "${NAMESPACE}" -l app.kubernetes.io/name=envoy-gateway --timeout=300s

echo ""
echo "Verifying deployment..."
kubectl get pods -n "${NAMESPACE}"

echo ""
echo "Checking GatewayClass..."
kubectl get gatewayclass

echo ""
echo "=== Envoy Gateway Deployed Successfully ==="
echo ""
echo "Next steps:"
echo "  1. Create a Gateway resource"
echo "  2. Create HTTPRoutes"
echo "  3. Test with sample application"
echo ""
echo "Example Gateway resource:"
cat << 'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: my-gateway
  namespace: gateway-system
spec:
  gatewayClassName: envoy-gateway
  listeners:
  - name: http
    port: 80
    protocol: HTTP
    hostname: "*.example.com"
  - name: https
    port: 443
    protocol: HTTPS
    hostname: "*.example.com"
    tls:
      certificateRefs:
      - name: example-com-tls
        namespace: default
EOF
echo ""
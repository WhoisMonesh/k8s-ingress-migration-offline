#!/bin/bash
# 01-install-gateway-crds.sh - Install Gateway API v1.5.0 CRDs

set -e

GATEWAY_API_VERSION="v1.5.0"
MANIFEST_URL="https://github.com/kubernetes-sigs/gateway-api/releases/download/${GATEWAY_API_VERSION}/"

echo "=== Installing Gateway API CRDs ==="
echo "Version: ${GATEWAY_API_VERSION}"
echo ""

# Check prerequisites
if ! kubectl cluster-info &> /dev/null; then
  echo "ERROR: Cannot access Kubernetes cluster"
  exit 1
fi

# Check if already installed
if kubectl get crd gatewayclasses.gateway.networking.k8s.io &> /dev/null; then
  echo "Gateway API CRDs already installed."
  echo "Checking version..."

  # Get installed version
  INSTALLED_VERSION=$(kubectl get crd gatewayclasses.gateway.networking.k8s.io -o jsonpath='{.metadata.annotations.gateway\\.networking\\.k8s\\.io\\/version}' 2>/dev/null || echo "unknown")
  echo "  Installed version: ${INSTALLED_VERSION}"

  if [ "$INSTALLED_VERSION" == "$GATEWAY_API_VERSION" ]; then
    echo "  Already at ${GATEWAY_API_VERSION}, skipping install."
    exit 0
  fi

  echo "  Upgrading to ${GATEWAY_API_VERSION}..."
fi

echo "Downloading Gateway API manifests..."

# Download standard install manifest
STANDARD_MANIFEST="/tmp/gateway-api-standard.yaml"
if curl -sfL "${MANIFEST_URL}standard-install.yaml" -o "$STANDARD_MANIFEST"; then
  echo "  Downloaded standard-install.yaml"
else
  echo "ERROR: Failed to download standard-install.yaml"
  exit 1
fi

echo "Applying Gateway API CRDs..."
kubectl apply -f "$STANDARD_MANIFEST"

echo ""
echo "Verifying CRDs installed..."

# Wait for CRDs to be established
echo "  Waiting for CRDs to be established..."
kubectl wait --for=condition=established crd/gatewayclasses.gateway.networking.k8s.io --timeout=60s
kubectl wait --for=condition=established crd/gateways.gateway.networking.k8s.io --timeout=60s
kubectl wait --for=condition=established crd/httproutes.gateway.networking.k8s.io --timeout=60s

echo ""
echo "Installed CRDs:"
kubectl get crd | grep gateway.networking.k8s.io

echo ""
echo "=== Gateway API CRDs Installed Successfully ==="
echo ""

# Cleanup
rm -f "$STANDARD_MANIFEST"

echo "Next step: ./manifests/02-deploy-envoy-gateway.sh"
echo ""
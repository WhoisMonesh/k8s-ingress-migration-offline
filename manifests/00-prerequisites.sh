#!/bin/bash
# 00-prerequisites.sh - Check prerequisites for Gateway API installation

set -e

echo "=== Gateway API Prerequisites Check ==="
echo ""

# Check kubectl access
echo "Checking kubectl access..."
if ! kubectl cluster-info &> /dev/null; then
  echo "ERROR: Cannot access Kubernetes cluster. Check kubeconfig."
  exit 1
fi
echo "  Kubernetes cluster accessible"

# Check kubectl version
echo "Checking kubectl version..."
KUBECTL_VERSION=$(kubectl version --short 2>/dev/null | grep "Client" | grep -oE '[0-9]+\.[0-9]+')
KUBECTL_MAJOR=$(echo $KUBECTL_VERSION | cut -d. -f1)
KUBECTL_MINOR=$(echo $KUBECTL_VERSION | cut -d. -f2)
echo "  kubectl version: v${KUBECTL_VERSION}"

# Check Kubernetes server version
echo "Checking Kubernetes server version..."
SERVER_VERSION=$(kubectl version --short 2>/dev/null | grep "Server" | grep -oE '[0-9]+\.[0-9]+')
SERVER_MAJOR=$(echo $SERVER_VERSION | cut -d. -f1)
SERVER_MINOR=$(echo $SERVER_VERSION | cut -d. -f2)
echo "  Server version: v${SERVER_VERSION}"

if [ "$SERVER_MAJOR" -lt 1 ] || ([ "$SERVER_MAJOR" -eq 1 ] && [ "$SERVER_MINOR" -lt 26 ]); then
  echo "ERROR: Kubernetes server version must be >= 1.26 for Gateway API v1.5"
  echo "       Current version: v${SERVER_VERSION}"
  exit 1
fi
echo "  Kubernetes version OK (>= 1.26)"

# Check cluster-admin access
echo "Checking cluster-admin access..."
if ! kubectl auth can-i create crds &> /dev/null; then
  echo "ERROR: Insufficient permissions. Need cluster-admin to install CRDs."
  exit 1
fi
echo "  Cluster-admin access confirmed"

# Check if Gateway API CRDs already exist
echo "Checking for existing Gateway API CRDs..."
if kubectl get crd gatewayclasses.gateway.networking.k8s.io &> /dev/null; then
  echo "  Gateway API CRDs already installed"
  EXISTING_CRDS=true
else
  echo "  Gateway API CRDs not found (will install)"
  EXISTING_CRDS=false
fi

# Check for existing ingress-nginx
echo "Checking for existing Ingress NGINX..."
if kubectl get ns ingress-nginx &> /dev/null; then
  echo "  Ingress NGINX namespace found"
  if kubectl get deployment -n ingress-nginx &> /dev/null; then
    echo "  Ingress NGINX controller running"
  fi
else
  echo "  Ingress NGINX not installed"
fi

# Check for existing Gateway controllers
echo "Checking for existing Gateway API controllers..."
if kubectl get ns gateway-system &> /dev/null; then
  echo "  gateway-system namespace found"
  if kubectl get pods -n gateway-system &> /dev/null; then
    echo "  Gateway controller may be installed"
  fi
else
  echo "  No Gateway API controller found"
fi

echo ""
echo "=== Prerequisites Summary ==="
echo "  Kubernetes Server: v${SERVER_VERSION}"
echo "  kubectl Client: v${KUBECTL_VERSION}"
echo "  Gateway API CRDs: $([ "$EXISTING_CRDS" = true ] && echo "Installed" || echo "Not installed")"
echo "  Cluster Admin: Yes"
echo ""
echo "Ready to install Gateway API CRDs."
echo ""
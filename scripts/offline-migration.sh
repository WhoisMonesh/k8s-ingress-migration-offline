#!/bin/bash
# offline-migration.sh - Complete offline migration from Ingress NGINX to Gateway API

set -e

echo "╔════════════════════════════════════════════════════════════╗"
echo "║  Ingress NGINX to Gateway API - Offline Migration         ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_step() {
    echo -e "${GREEN}[STEP]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check prerequisites
log_step "Checking prerequisites..."

if ! kubectl cluster-info &> /dev/null; then
    log_error "Cannot access Kubernetes cluster. Check kubeconfig."
    exit 1
fi
echo "  ✓ Kubernetes cluster accessible"

# Check if offline images are loaded
log_step "Checking container images..."
if docker images | grep -q "envoy-gateway"; then
    echo "  ✓ Envoy Gateway image loaded"
else
    log_warn "Envoy Gateway image not found. Run ./images/load-images.sh first."
fi

# Step 1: Install Gateway API CRDs (from local files)
log_step "Step 1: Installing Gateway API CRDs..."
if [ -f "../gateway-api-crds/standard-install.yaml" ]; then
    kubectl apply -f ../gateway-api-crds/standard-install.yaml
    echo "  ✓ Gateway API CRDs installed"
else
    log_error "Gateway API CRDs manifest not found at ../gateway-api-crds/standard-install.yaml"
    exit 1
fi

# Wait for CRDs
kubectl wait --for=condition=established crd/gatewayclasses.gateway.networking.k8s.io --timeout=60s
kubectl wait --for=condition=established crd/gateways.gateway.networking.k8s.io --timeout=60s
kubectl wait --for=condition=established crd/httproutes.gateway.networking.k8s.io --timeout=60s
echo "  ✓ CRDs established"

# Step 2: Deploy Envoy Gateway
log_step "Step 2: Deploying Envoy Gateway..."
if [ -f "../envoy-gateway/envoy-gateway.yaml" ]; then
    kubectl apply -f ../envoy-gateway/envoy-gateway.yaml
    echo "  ✓ Envoy Gateway deployed"
else
    log_warn "Envoy Gateway manifest not found. Using Helm installation..."
    # Helm installation as fallback
    helm install envoy-gateway ../envoy-gateway/ -n gateway-system --create-namespace
fi

# Wait for Envoy Gateway to be ready
log_step "Waiting for Envoy Gateway to be ready..."
kubectl wait --for=condition=ready pod -l app=envoy-gateway -n gateway-system --timeout=120s
echo "  ✓ Envoy Gateway is ready"

# Step 3: Audit existing Ingress resources
log_step "Step 3: Auditing existing Ingress resources..."
if [ -f "./audit-ingress.sh" ]; then
    ./audit-ingress.sh
else
    log_warn "audit-ingress.sh not found. Manual Ingress audit required."
fi

# Step 4: Convert Ingress to HTTPRoute
log_step "Step 4: Converting Ingress to HTTPRoute..."
if [ -f "../ingress2gateway/ingress2gateway-linux-amd64" ]; then
    echo "  ingress2gateway binary found"
    echo "  Usage: ../ingress2gateway/ingress2gateway-linux-amd64 print --input-file YOUR_INGRESS.yaml --providers=ingress-nginx"
else
    log_warn "ingress2gateway binary not found. Download and place in ../ingress2gateway/"
fi

# Step 5: Validate
log_step "Step 5: Validation..."
echo "  Checking Gateway status..."
kubectl get gateway -A

echo ""
echo "╔════════════════════════════════════════════════════════════╗"
echo "║  Offline Migration Complete - Next Steps                     ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""
echo "1. Convert your Ingress resources using ingress2gateway"
echo "2. Apply converted HTTPRoutes"
echo "3. Run parallel testing"
echo "4. Update DNS to point to Gateway API"
echo "5. Monitor for 24-48 hours"
echo "6. Decommission Ingress NGINX"
echo ""
echo "For detailed instructions, see docs/OFFLINE-SPECIFIC.md"
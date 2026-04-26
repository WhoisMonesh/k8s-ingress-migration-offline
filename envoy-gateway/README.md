# Envoy Gateway - Offline Installation

This directory contains Envoy Gateway installation files for air-gapped environments.

## Files

- `envoy-gateway.yaml` - Standard installation manifest (offline)
- `values.yaml` - Helm values for air-gapped installation
- `Chart.yaml` - Helm chart metadata

## Prerequisites

Before installation, ensure:
1. Gateway API CRDs are installed (`../gateway-api-crds/standard-install.yaml`)
2. Container images are loaded (`../images/load-images.sh`)

## Installation

### Option 1: Direct Manifest (Recommended for offline)

```bash
# Update image references to your private registry first
# Then apply:
kubectl apply -f envoy-gateway.yaml
```

### Option 2: Helm Installation

```bash
helm install envoy-gateway ./ -n gateway-system --create-namespace
```

## Image Reference Update

Before applying, update image references in `envoy-gateway.yaml`:

```yaml
# Original
image: envoy-gateway/envoy-gateway:v1.8.0-rc.0

# Updated (your private registry)
image: your-private-registry/envoy-gateway:v1.8.0-rc.0
```

## Verify Installation

```bash
# Check pods
kubectl get pods -n gateway-system

# Check GatewayClass
kubectl get gatewayclass

# Describe gateway
kubectl describe gateway -n gateway-system
```

## Version

Envoy Gateway Version: **v1.8.0-rc.0**

## Troubleshooting

### Image Pull Error
- Ensure images are loaded: `docker images | grep envoy-gateway`
- Update image reference to your private registry
- Push images to your registry

### Gateway Not Accepted
- Check GatewayClass: `kubectl get gatewayclass`
- Verify CRDs installed: `kubectl get crd gatewayclasses.gateway.networking.k8s.io`

## More Information

See docs/11-CONTROLLER-COMPARISON.md for Envoy Gateway vs other controllers.
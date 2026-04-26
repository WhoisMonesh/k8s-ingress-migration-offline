# Gateway API CRDs - v1.5.0

This directory contains the Gateway API v1.5.0 CRD manifests for offline installation.

## Files

- `standard-install.yaml` - Standard installation with all stable CRDs
- `experimental-install.yaml` - Includes experimental channel CRDs

## Usage

```bash
# Install standard CRDs
kubectl apply -f standard-install.yaml

# Verify installation
kubectl get crd gatewayclasses.gateway.networking.k8s.io
kubectl get crd gateways.gateway.networking.k8s.io
kubectl get crd httproutes.gateway.networking.k8s.io

# Install experimental CRDs (if needed)
kubectl apply -f experimental-install.yaml
```

## CRDs Included

### Core Resources (GA)
- GatewayClass (`gatewayclasses.gateway.networking.k8s.io`)
- Gateway (`gateways.gateway.networking.k8s.io`)
- HTTPRoute (`httproutes.gateway.networking.k8s.io`)

### Extended Resources
- TCPRoute (`tcproutes.gateway.networking.k8s.io`)
- UDPRoute (`udproutes.gateway.networking.k8s.io`)
- TLSRoute (`tlsroutes.gateway.networking.k8s.io`)
- GRPCRoute (`grpcroutes.gateway.networking.k8s.io`)

### Experimental Resources
- IngressClass (`ingressclasses.networking.k8s.io`)

## Version

Gateway API Version: **v1.5.0** (GA/Stable)

## Source

These manifests are extracted from the official Kubernetes Gateway API releases.
For updates, visit: https://github.com/kubernetes-sigs/gateway-api/releases/tag/v1.5.0
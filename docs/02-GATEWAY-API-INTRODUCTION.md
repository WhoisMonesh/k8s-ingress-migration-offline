# Kubernetes Gateway API Introduction

## What is Gateway API?

The **Kubernetes Gateway API** is an official Kubernetes specification that defines a set of resources for managing ingress and service traffic. It succeeds the original Ingress API and provides a more expressive, extensible, and role-based approach to cluster traffic management.

## Three-Tier Resource Model

Unlike the simple Ingress resource, Gateway API uses a three-layer resource model:

| Resource | Purpose | Defined By |
|----------|---------|------------|
| `GatewayClass` | Infrastructure template (like a driver) | Cluster operators / Infrastructure providers |
| `Gateway` | Actual gateway/reverse proxy instance | Cluster operators |
| `HTTPRoute` / `GRPCRoute` / `TCPRoute` / `TLSRoute` | Routing rules | Application developers |

This model enables **role-based separation**: infrastructure providers, cluster operators, and application developers each manage their own resources without interfering with each other.

## Current Version and Stability

**Current Version: v1.5.0** (released February 27, 2026)

The Gateway API has achieved **General Availability (GA)** status. The following resources are considered **stable** (Standard Channel):

### GA/Stable Resources (v1.5.0)
- `GatewayClass` - GA since v0.5.0
- `Gateway` - GA since v0.5.0
- `HTTPRoute` - GA since v0.5.0 (Ingress) / v1.1.0 (Service mesh/GAMMA)
- `GRPCRoute` - GA since v1.1.0
- `TCPRoute` - GA since v0.5.0
- `TLSRoute` - GA since v1.5.0
- `ReferenceGrant` - GA since v1.5.0

### Version History

| Version | Release Date | Key Features Promoted to Standard |
|---------|--------------|-----------------------------------|
| **v1.0** | October 2023 | Core routes (HTTP, TCP, TLS) |
| **v1.1** | May 2024 | Service mesh support (GAMMA), GRPCRoute, ParentReference Port |
| **v1.2** | November 2024 | HTTPRoute timeouts, WebSocket support, retry policies |
| **v1.5** | February 2026 | ListenerSet, TLSRoute v1, HTTPRoute CORS filter, Client Certificate Validation (mTLS) |

### Minimum Kubernetes Version

Gateway API v1.5.0 requires **Kubernetes 1.26+**

## Available Implementations

As of Gateway API v1.5, seven implementations are fully conformant:

| Implementation | Version | Conformance Score |
|----------------|---------|-------------------|
| **Envoy Gateway** | v1.8.0-rc.0 | 33-34/35 |
| **agentgateway** | v1.0.0 | 35/35 |
| **Cilium Gateway API** | v1.17.0 | Full conformant |
| **NGINX Gateway Fabric** | v2.5.0 | 26/35 |
| **Traefik** | v3.7 | 14/35 |
| **Istio** | v1.24.0 | Full conformant |
| **Kong** | v3.2.0 | Full conformant |
| **HAProxy Ingress** | v0.17.0-alpha.1 | 8/35 |
| **Airwall/Microgateway** | v5.0.0 | 28/35 |

### Key Implementations

**Envoy Gateway** (CNCF graduated project):
- Purpose-built for Gateway API
- Native OIDC and rate limiting included
- Fastest control plane propagation
- 100% open source, no enterprise tier
- **Recommended for most use cases**

**NGINX Gateway Fabric**:
- Best migration path for existing Ingress-NGINX users
- Smooth transition from ingress-nginx
- Lower memory footprint than Envoy
- NGINX-specific features available

**Cilium Gateway API**:
- eBPF-based networking
- Best for Cilium CNI users
- High performance, kernel-level packet processing

## Key Concepts

### GatewayClass

A `GatewayClass` is a cluster-wide resource that represents a type of gateway implementation. It's similar to how `StorageClass` works for storage providers.

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: envoy-gateway
spec:
  controllerName: gateway.envoyproxy.io/gatewayclass-controller
```

### Gateway

A `Gateway` is the actual gateway instance. It defines listeners (ports, protocols, TLS) and is configured by cluster operators.

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: prod-gateway
spec:
  gatewayClassName: envoy-gateway
  listeners:
  - name: https
    port: 443
    protocol: HTTPS
    hostname: "*.example.com"
    tls:
      certificateRefs:
      - name: example-com-tls
```

### HTTPRoute

An `HTTPRoute` defines routing rules for HTTP traffic. It can reference a Gateway and specifies hostnames, paths, and backend services.

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: app-route
spec:
  parentRefs:
  - name: prod-gateway
  hostnames:
  - "app.example.com"
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /api
    backendRefs:
    - name: app-service
      port: 8080
```

### ReferenceGrant

`ReferenceGrant` enables cross-namespace routing by explicitly allowing a HTTPRoute to reference backends in other namespaces.

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: ReferenceGrant
metadata:
  name: allow-app-access
  namespace: backend
spec:
  from:
  - group: gateway.networking.k8s.io
    kind: HTTPRoute
    namespace: app
  to:
  - group: ""
    kind: Service
```

## Benefits Over Ingress NGINX

1. **Standardized** - Portable across all implementations
2. **Role-based** - Clear separation of concerns
3. **Secure by default** - Cross-namespace requires explicit ReferenceGrant
4. **Rich features** - Native support for traffic splitting, retries, timeouts, CORS, mTLS
5. **Actively maintained** - CNCF-backed, regular releases
6. **Conformance tested** - All implementations must pass conformance tests

## Documentation

- [Official Gateway API Documentation](https://gateway-api.sigs.k8s.io/)
- [Kubernetes Gateway API Concepts](https://gateway-api.sigs.k8s.io/concepts/roles-and-personas)
- [Migrating from Ingress NGINX](https://gateway-api.sigs.k8s.io/guides/getting-started/migrating-from-ingress-nginx/)

## Next Steps

- [Compare Ingress NGINX vs Gateway API](03-COMPARISON.md)
- [Review Advantages and Disadvantages](04-ADVANTAGES-DISADVANTAGES.md)
- [See Migration Strategy](06-MIGRATION-STRATEGY.md)
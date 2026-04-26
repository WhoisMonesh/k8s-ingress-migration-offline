# Gateway API Controller Comparison

## Overview

Multiple Gateway API implementations exist. This guide compares them to help you choose the right one for your use case.

## Implementation Comparison Table

| Implementation | Version | Conformance | Type | Best For |
|----------------|---------|-------------|------|----------|
| **Envoy Gateway** | v1.8.0-rc.0 | 33-34/35 | CNCF Graduated | Cloud-native, highest conformance |
| **agentgateway** | v1.0.0 | 35/35 | Open Source | Maximum conformance |
| **Cilium Gateway** | v1.17.0 | Full | CNCF Incubating | Cilium CNI users |
| **NGINX Gateway Fabric** | v2.5.0 | 26/35 | Commercial (F5) | NGINX familiarity |
| **Traefik** | v3.7 | 14/35 | Open Source | Existing Traefik users |
| **Istio** | v1.24.0 | Full | Open Source | Existing Istio users |
| **Kong** | v3.2.0 | Full | Commercial | API management needs |

## Envoy Gateway (Recommended)

### Overview

Envoy Gateway is a CNCF graduated project purpose-built for Gateway API. It uses Envoy as the underlying proxy.

### Strengths

| Feature | Status |
|---------|--------|
| Highest conformance | 33-34/35 |
| Native OIDC support | Built-in |
| Native rate limiting | Built-in |
| 100% open source | No enterprise tier |
| Fastest control plane propagation | Envoy xDS |
| Active development | Regular releases |

### Use Cases

- **New deployments** requiring highest conformance
- **Cloud-native** environments with CI/CD pipelines
- **Security-focused** deployments needing OIDC/rate limiting
- **Multi-team** organizations needing role-based separation

### Deployment

```bash
# Official recommended deployment
./manifests/02-deploy-envoy-gateway.sh
```

### Configuration Example

```yaml
apiVersion: gateway.envoyproxy.io/v1
kind: EnvoyGateway
metadata:
  name: eg
spec:
  gateway:
    controllerName: gateway.envoyproxy.io/gatewayclass-controller
```

## NGINX Gateway Fabric

### Overview

NGINX Gateway Fabric is the official migration path for Ingress NGINX users. Developed by F5 (NGINX Inc.).

### Strengths

| Feature | Status |
|---------|--------|
| Familiar NGINX syntax | Yes |
| Lower memory footprint | vs Envoy |
| Migration path from ingress-nginx | Native |
| NGINX-specific features | Available |

### Use Cases

- **Existing Ingress NGINX users** wanting familiar config
- **Memory-constrained** environments
- **Teams with NGINX experience**

### Deployment

```bash
./manifests/03-deploy-nginx-gateway-fabric.sh
```

### Migration Advantage

If you're coming from Ingress NGINX:
- Similar annotation handling
- NGINX-specific features available
- Familiar logging and debugging

### Limitations

- Lower conformance (26/35)
- Some Gateway API features not yet supported
- Commercial support available from F5

## Cilium Gateway API

### Overview

Cilium Gateway API uses Cilium's eBPF-based networking for high performance.

### Strengths

| Feature | Status |
|---------|--------|
| eBPF-based networking | Yes |
| Kernel-level packet processing | Yes |
| High performance | Excellent |
| Integration with Cilium CNI | Native |

### Use Cases

- **Cilium CNI** users
- **High-performance** requirements
- **Low-latency** applications
- **eBPF-based** networking environments

### Requirements

- Cilium as CNI
- Kubernetes 1.26+

### Limitations

- Tied to Cilium ecosystem
- Requires Cilium deployment

## Istio

### Overview

Istio provides a full service mesh with Gateway API support built in.

### Strengths

| Feature | Status |
|---------|--------|
| Full service mesh | Yes |
| mTLS everywhere | Native |
| Traffic management | Advanced |
| Existing Istio users | Perfect fit |

### Use Cases

- **Existing Istio** deployments
- **Service mesh** requirements
- **mTLS** across services
- **Advanced traffic** management

### Integration

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: istio-ingressgateway
  namespace: istio-system
spec:
  gatewayClassName: istio
```

### Limitations

- Larger resource footprint
- More complex than standalone Gateway API
- Steeper learning curve if not already using Istio

## Kong Gateway

### Overview

Kong provides API gateway capabilities with Gateway API support.

### Strengths

| Feature | Status |
|---------|--------|
| API management | Built-in |
| Plugins | Extensive |
| Enterprise support | Available |
| Existing Kong users | Perfect fit |

### Use Cases

- **API management** requirements
- **Existing Kong** deployments
- **Plugin ecosystem** needed
- **Enterprise** support requirements

### Limitations

- Commercial for full features
- Different deployment model

## Traefik

### Overview

Traefik is a popular ingress controller with Gateway API support.

### Strengths

| Feature | Status |
|---------|--------|
| Easy configuration | Yes |
| Dynamic config | Yes |
| Low resource footprint | Yes |
| Existing Traefik users | Good fit |

### Use Cases

- **Existing Traefik** users
- **Simple** requirements
- **Quick setup** needs

### Limitations

- Lower conformance (14/35)
- Less feature-rich than others
- Less active Gateway API development

## Comparison Matrix

| Feature | Envoy Gateway | NGINX GW Fabric | Cilium | Istio | Kong | Traefik |
|---------|---------------|-----------------|--------|-------|------|---------|
| Conformance | 33-34 | 26 | Full | Full | Full | 14 |
| OIDC/Rate Limiting | Native | Via extension | Via extension | Via extension | Via plugin | Via plugin |
| Open Source | 100% | Partial | 100% | 100% | Partial | 100% |
| Memory Footprint | Medium | Low | Low | High | Medium | Low |
| Migration from Ingress-NGINX | Good | Best | Good | Good | Good | Good |
| Service Mesh | No | No | Yes | Yes | No | No |
| CNCF Project | Graduated | No | Incubating | Graduated | No | No |

## Decision Guide

### Choose Envoy Gateway if:
- You want highest conformance
- You need native OIDC/rate limiting
- You want 100% open source
- You're starting fresh
- You need fast control plane propagation

### Choose NGINX Gateway Fabric if:
- You're migrating from Ingress NGINX
- You prefer NGINX syntax
- You need lower memory footprint
- You want commercial support option

### Choose Cilium if:
- You use Cilium CNI
- You need eBPF performance
- You want kernel-level networking

### Choose Istio if:
- You already use Istio
- You need full service mesh
- You need mTLS everywhere
- You have advanced traffic management needs

### Choose Kong if:
- You need API management features
- You have existing Kong deployment
- You want enterprise support

### Choose Traefik if:
- You have simple requirements
- You prefer easy configuration
- You're an existing Traefik user

## Portability

**Important**: HTTPRoute, Gateway, and other Gateway API resources are **portable** across implementations. Your routing configuration will work regardless of which controller you choose.

```yaml
# This HTTPRoute works with ANY conformant Gateway API implementation
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: my-app
spec:
  parentRefs:
  - name: my-gateway  # Implementation-specific
  hostnames:
  - app.example.com
  rules:
  - backendRefs:
    - name: my-app
      port: 8080
```

However, **implementation-specific extensions** (like Envoy's BackendTrafficPolicy) are not portable.

---

## Next Steps

- [See Migration Strategy](06-MIGRATION-STRATEGY.md)
- [Review Decommission Process](12-DECOMMISSION-INGRESS.md)
- [Start Migration](06-MIGRATION-STRATEGY.md)
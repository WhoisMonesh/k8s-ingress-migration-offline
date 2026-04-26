# Feature Comparison: Ingress NGINX vs Gateway API

## Overview

This document provides a detailed comparison of features between Ingress NGINX and Kubernetes Gateway API.

## Feature Comparison Table

| Feature | Ingress NGINX | Gateway API |
|---------|---------------|-------------|
| **HTTPRoute** | Ingress object | Native HTTPRoute resource |
| **GRPCRoute** | Not supported | Native GRPCRoute (GA since v1.1) |
| **TCP routing** | Ingress + tcp-services configmap | TCPRoute, TLSRoute |
| **TLS termination** | Single mode | Passthrough, Terminate, Origination |
| **WebSocket** | Annotation (`nginx.ingress.kubernetes.io/use-regex`) | Native `appProtocol: kubernetes.io/ws` |
| **HTTP/2** | Annotation | Native `appProtocol: kubernetes.io/h2c` |
| **Canary routing** | Separate Ingress + `canary-weight` annotation | Single HTTPRoute with weighted `backendRefs` |
| **Header-based routing** | Annotation-based | Native header match rules |
| **Path rewrites** | `rewrite-target` annotation | Native `URLRewrite` filter |
| **CORS** | Annotation (`enable-cors`) | Native CORS filter (GA since v1.5) |
| **Rate limiting** | Annotation + ConfigMap | BackendTrafficPolicy (Envoy) or implementation-specific |
| **Authentication** | NGINX Plus only | Native OIDC (Envoy Gateway) |
| **Traffic mirroring** | Annotation-based | Percentage-based mirroring (v1.2) |
| **Retry policies** | Annotation-based | Native retry support (v1.2) |
| **Timeout configuration** | Annotation-based | Native HTTPRoute timeouts (v1.2) |
| **mTLS / Client certificates** | Annotation-based | Native client cert validation (GA since v1.5) |
| **Role separation** | None (all on shared infrastructure) | Three-tier model (Provider/Operator/Developer) |
| **Cross-namespace routing** | Implicit, unrestricted (security risk) | Requires explicit ReferenceGrant |
| **Service mesh support** | Separate configuration | Routes can target Services directly (GAMMA) |

## Annotation to Native Field Mapping

| Ingress NGINX Annotation | Gateway API Equivalent |
|--------------------------|------------------------|
| `kubernetes.io/ingress.class` | `gatewayClassName` in Gateway |
| `nginx.ingress.kubernetes.io/ssl-redirect` | `RequestRedirect` filter |
| `nginx.ingress.kubernetes.io/rewrite-target` | `URLRewrite` filter |
| `nginx.ingress.kubernetes.io/canary-weight` | Weighted `backendRefs` |
| `nginx.ingress.kubernetes.io/enable-cors` | HTTPRoute CORS filter (GA in v1.5) |
| `nginx.ingress.kubernetes.io/canary-by-header` | Header match rules in HTTPRoute |
| `nginx.ingress.kubernetes.io/use-regex` | `path.type: RegularExpression` |
| `nginx.ingress.kubernetes.io/proxy-body-size` | Implementation-specific policy |
| `nginx.ingress.kubernetes.io/proxy-buffer-size` | Implementation-specific |
| `nginx.ingress.kubernetes.io/limit-rps` | BackendTrafficPolicy (Envoy) or implementation-specific |
| `nginx.ingress.kubernetes.io/limit-connections` | BackendTrafficPolicy (Envoy) or implementation-specific |
| `nginx.ingress.kubernetes.io/auth-url` | ExtAuthFilter (Istio, Envoy Gateway) |
| `nginx.ingress.kubernetes.io/auth-basic-*` | ExtAuthFilter (Istio, Envoy Gateway) |

## What Does NOT Migrate Directly

Some Ingress NGINX annotations have **no direct Gateway API equivalent**. These require manual redesign or implementation-specific solutions:

### Not Supported

| Annotation | Reason |
|------------|--------|
| `configuration-snippet` | No Gateway API equivalent - security risk in Ingress NGINX anyway |
| `server-snippet` | No Gateway API equivalent |
| `proxy-body-size` | Implementation-specific policy (Envoy uses BackendTrafficPolicy) |
| `proxy-buffer-size` | Implementation-specific |
| `limit-rps` / `limit-rpm` / `limit-connections` | Use BackendTrafficPolicy (Envoy) or implementation-specific |
| `proxy-read-timeout` | Use HTTPRoute timeouts (native in v1.2+) |
| `proxy-send-timeout` | Use HTTPRoute timeouts (native in v1.2+) |
| `proxy-http-version` | Use appProtocol field |

### Requires Implementation-Specific Extensions

| Feature | Ingress NGINX | Gateway API Alternative |
|---------|---------------|------------------------|
| Global rate limiting | ConfigMap with `limit` directives | BackendTrafficPolicy with RateLimitFilter |
| Global cors configuration | ConfigMap | HTTPRoute-level CORS filter |
| Custom error pages | `custom-http-errors` annotation | Implementation-specific |
| modsecurity | `enable-owasp-modsecurity-crs` annotation | Implementation-specific (Envoy uses WAF) |
| geo-ip | `geoip-*` annotations | Implementation-specific |

## Resource Mapping

| Ingress Concept | Gateway API Resource |
|----------------|---------------------|
| `ingressClassName` | `gatewayClassName` in Gateway |
| `defaultBackend` | Catchall HTTPRoute with no hostname |
| `tls[].hosts` | HTTPS Listener (port 443, protocol HTTPS) |
| `tls[].secretName` | `listeners[].tls.certificateRefs` |
| `rules[].host` | Separate Gateway HTTP Listeners with matching hostname |
| `rules[].http.paths[].path` | `rules[].matches[].path.value` |
| `rules[].http.paths[].pathType` | `rules[].matches[].path.type` (Exact, Prefix, RegularExpression) |
| `rules[].http.paths[].backend` | `rules[].backendRefs[]` |

## TLS Modes

### Ingress NGINX
- Single TLS termination mode
- SNI-based routing supported
- Client certificate verification via annotation

### Gateway API

Supports three TLS modes:

1. **Passthrough** - TLS traffic is passed through to the backend without termination
2. **Terminate** - TLS is terminated at the Gateway (most common)
3. **Origination** - Gateway terminates TLS, then originates new TLS to backend

```yaml
listeners:
- name: https-passthrough
  port: 443
  protocol: HTTPS
  tls:
    mode: Passthrough
  # No certificateRefs for passthrough

- name: https-terminate
  port: 443
  protocol: HTTPS
  tls:
    mode: Terminate
    certificateRefs:
    - name: my-tls-cert

- name: https-origination
  port: 443
  protocol: HTTPS
  tls:
    mode: Terminate
    certificateRefs:
    - name: my-tls-cert
    options:
      # Backend TLS configuration for origination
```

## Path Matching

### Ingress NGINX
- `pathType: ImplementationSpecific` - controller decides
- `pathType: Exact` - exact match
- `pathType: Prefix` - prefix match
- `use-regex` annotation enables regex (all paths share the flag)

### Gateway API

Three path types:
- `Exact` - exact path match
- `Prefix` - header-based prefix match
- `RegularExpression` - PCRE-compatible regex (per path rule)

```yaml
rules:
- matches:
  - path:
      type: PathPrefix
      value: /api/v1
  - path:
      type: Exact
      value: /healthz
  - path:
      type: RegularExpression
      value: "^/users/[0-9]+$"
```

## Migration Example

### Ingress NGINX

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: my-app
  annotations:
    nginx.ingress.kubernetes.io/ssl-redirect: "true"
    nginx.ingress.kubernetes.io/rewrite-target: /api/$2
    nginx.ingress.kubernetes.io/canary-weight: "10"
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - app.example.com
    secretName: app-tls
  rules:
  - host: app.example.com
    http:
      paths:
      - path: /v1(/|$)(.*)
        pathType: ImplementationSpecific
        backend:
          service:
            name: my-app
            port:
              number: 80
```

### Equivalent Gateway API

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: my-gateway
spec:
  gatewayClassName: envoy-gateway
  listeners:
  - name: https
    hostname: app.example.com
    port: 443
    protocol: HTTPS
    tls:
      certificateRefs:
      - name: app-tls
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: my-app-route
spec:
  parentRefs:
  - name: my-gateway
  hostnames:
  - app.example.com
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /v1
    filters:
    - type: URLRewrite
      urlRewrite:
        path:
          type: ReplacePrefixMatch
          replacePrefixMatch: /api
    backendRefs:
    - name: my-app
      port: 80
      weight: 10
    - name: my-app-stable
      port: 80
      weight: 90
```

## Next Steps

- [Review Advantages and Disadvantages](04-ADVANTAGES-DISADVANTAGES.md)
- [See Migration Strategy](06-MIGRATION-STRATEGY.md)
- [Learn about Traffic Splitting](09-TRAFFIC-SPLITTING.md)
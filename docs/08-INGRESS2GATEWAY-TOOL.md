# ingress2gateway Tool

## Overview

**ingress2gateway** is the official SIG-Network tool for converting Ingress resources to Gateway API equivalents. It was released on March 20, 2026 as the primary migration assistant.

## Tool Information

| Property | Value |
|----------|-------|
| **Version** | v1.0.0 |
| **Release Date** | March 20, 2026 |
| **Repository** | kubernetes-sigs/ingress2gateway |
| **Supported Annotations** | 30+ Ingress NGINX annotations |

## Installation

### Via Go

```bash
go install github.com/kubernetes-sigs/ingress2gateway@v1.0.0
```

### Via Homebrew

```bash
brew install ingress2gateway
```

### From Source

```bash
git clone https://github.com/kubernetes-sigs/ingress2gateway.git
cd ingress2gateway
go build -o ingress2gateway ./cmd/ingress2gateway
```

## Usage

### Convert from File

```bash
ingress2gateway print --input-file my-ingress.yaml --providers=ingress-nginx > converted.yaml
```

### Convert from Cluster

```bash
# Convert all Ingress in a specific namespace
ingress2gateway print --namespace my-namespace --providers=ingress-nginx > converted.yaml

# Convert all Ingress in the cluster
ingress2gateway print --providers=ingress-nginx > converted.yaml
```

### Specify Provider

```bash
# For Ingress NGINX
ingress2gateway print --input-file ingress.yaml --providers=ingress-nginx

# For other ingress controllers, specify accordingly
ingress2gateway print --input-file ingress.yaml --providers=<provider-name>
```

## Supported Annotations

The tool supports conversion of 30+ Ingress NGINX annotations:

### TLS Related

| Annotation | Gateway API Equivalent |
|------------|------------------------|
| `ssl-redirect` | `RequestRedirect` filter (HTTPS) |
| `force-ssl-redirect` | `RequestRedirect` filter (HTTPS) |
| `proxy-ssl-redirect` | TLS mode configuration |

### Routing

| Annotation | Gateway API Equivalent |
|------------|------------------------|
| `rewrite-target` | `URLRewrite` filter |
| `use-regex` | `path.type: RegularExpression` |
| `canary-weight` | Weighted `backendRefs` |
| `canary-by-header` | Header match rules |
| `canary-by-cookie` | Header match with cookie |

### CORS

| Annotation | Gateway API Equivalent |
|------------|------------------------|
| `enable-cors` | HTTPRoute CORS filter (GA in v1.5) |
| `cors-allow-origin` | CORS filter `allowedOrigins` |
| `cors-allow-methods` | CORS filter `allowedMethods` |
| `cors-allow-headers` | CORS filter `allowedHeaders` |

### Timeouts

| Annotation | Gateway API Equivalent |
|------------|------------------------|
| `proxy-connect-timeout` | `requestTimeout` in HTTPRoute |
| `proxy-read-timeout` | `requestTimeout` in HTTPRoute |
| `proxy-send-timeout` | `requestTimeout` in HTTPRoute |

### Backend Protocol

| Annotation | Gateway API Equivalent |
|------------|------------------------|
| `use-http2` | `appProtocol: kubernetes.io/h2c` |
| `proxy-http-version` | Protocol configuration |

## What the Tool Does NOT Do

### Critical: Annotations are NOT Copied

> **Important**: ingress2gateway does NOT copy annotations from Ingress to Gateway API. Provider-specific annotations must be manually translated to equivalent Gateway API features.

```bash
# The tool converts the STRUCTURE, not the ANNOTATIONS
# You must manually verify and add Gateway API features
```

### Untranslatable Annotations

The tool emits warnings for configuration that cannot be directly translated:

```
WARNING: annotation "nginx.ingress.kubernetes.io/configuration-snippet"
         has no Gateway API equivalent - manual review required

WARNING: annotation "nginx.ingress.kubernetes.io/proxy-buffer-size"
         requires implementation-specific policy - manual review required
```

### Requires Manual Review

The output ALWAYS requires thorough manual review before applying:

1. Verify all routes are correctly converted
2. Add any missing Gateway API features (not from annotations)
3. Create ReferenceGrants for cross-namespace refs
4. Verify TLS configuration
5. Test before applying to cluster

## Example Conversion

### Input (Ingress NGINX)

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: my-app
  annotations:
    nginx.ingress.kubernetes.io/ssl-redirect: "true"
    nginx.ingress.kubernetes.io/rewrite-target: /api/$2
    nginx.ingress.kubernetes.io/canary-weight: "10"
    nginx.ingress.kubernetes.io/enable-cors: "true"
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

### Output (Gateway API)

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: my-app-gateway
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
  - name: my-app-gateway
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
  - matches:
    - path:
        type: RegularExpression
        value: "^/v1(/|$)(.*)$"
    filters:
    - type: URLRewrite
      urlRewrite:
        path:
          type: ReplacePrefixMatch
          replacePrefixMatch: /api/$2
    backendRefs:
    - name: my-app
      port: 80
      weight: 10
    - name: my-app-stable
      port: 80
      weight: 90
```

**Note**: The output includes both `PathPrefix` and `RegularExpression` matches because the original used `ImplementationSpecific` with `use-regex`. Manual review is needed to determine which is appropriate.

## Post-Conversion Checklist

After running ingress2gateway:

- [ ] Review all converted resources
- [ ] Verify hostnames match between Gateway and HTTPRoute
- [ ] Check backend services exist with correct ports
- [ ] Create ReferenceGrant resources for cross-namespace routing
- [ ] Verify TLS certificate secrets exist
- [ ] Test with `kubectl apply --dry-run=server` first
- [ ] Apply and validate in cluster

## Limitations

### Not Supported

| Annotation | Limitation |
|------------|------------|
| `configuration-snippet` | No Gateway API equivalent |
| `server-snippet` | No Gateway API equivalent |
| Custom nginx config via ConfigMap | Requires redesign |

### Implementation-Specific

These require implementation-specific configuration after conversion:

| Feature | Implementation |
|---------|---------------|
| Rate limiting | BackendTrafficPolicy (Envoy) |
| Auth (OIDC) | ExtAuthFilter (Envoy Gateway) |
| Custom error pages | Implementation-specific |
| OWASP ModSecurity | Implementation-specific WAF |

## Integration Tests

The tool provides controller-level integration tests for behavioral equivalence:

```bash
# Run integration tests
ingress2gateway test --input-file my-ingress.yaml --provider=ingress-nginx

# This verifies the converted HTTPRoute produces same behavior as original Ingress
```

---

## Next Steps

- [Review Traffic Splitting](09-TRAFFIC-SPLITTING.md)
- [See Migration Strategy](06-MIGRATION-STRATEGY.md)
- [Review Health Verification](10-HEALTH-VERIFICATION.md)
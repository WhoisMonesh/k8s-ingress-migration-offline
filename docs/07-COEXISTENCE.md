# Coexistence: Running Both Controllers

## Overview

During migration, both Ingress NGINX and Gateway API controllers can run simultaneously. This document explains how they coexist and the patterns for safe operation.

## How Coexistence Works

Ingress NGINX and Gateway API controllers watch different API resources:

```
┌─────────────────────────────────────────────────────────────┐
│                      Load Balancer                          │
│            (Both controllers can share IP)                  │
└──────────────┬──────────────────────┬───────────────────────┘
               │                      │
    ┌──────────▼──────────┐  ┌────────▼────────────────────┐
    │  Ingress NGINX      │  │  Gateway API Controller      │
    │  Controller         │  │  (Envoy Gateway)              │
    │                     │  │                              │
    │  Watches:          │  │  Watches:                     │
    │  - Ingress resources │  │  - GatewayClass              │
    │  - IngressClass      │  │  - Gateway                   │
    │                     │  │  - HTTPRoute                 │
    └──────────┬──────────┘  │  - ReferenceGrant            │
               │             └────────┬────────────────────┘
    ┌──────────▼──────────┐  ┌────────▼────────────────────┐
    │  Old Services       │  │  New/Migrated Services     │
    │  (Still via Ingress)│  │  (Via HTTPRoute)           │
    └─────────────────────┘  └─────────────────────────────┘
```

**They do not conflict** because they watch different Kubernetes resources.

## Coexistence Patterns

### Pattern 1: Parallel Operation (Initial Testing)

Both controllers run, each potentially getting its own external IP. Use this for initial testing before any DNS changes.

```yaml
# Ingress NGINX - separate external IP
apiVersion: networking.k8s.io/v1
kind: Service
metadata:
  name: ingress-nginx-lb
  namespace: ingress-nginx
spec:
  type: LoadBalancer
  # Gets IP-A

---
# Envoy Gateway - separate external IP
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: my-gateway
spec:
  gatewayClassName: envoy-gateway
  # Gets IP-B
```

**Use case**: Validating Gateway API works before any traffic migration.

### Pattern 2: Selective Migration (Recommended)

Migrate one hostname or subdomain at a time. Keep Ingress NGINX for unchanged hostnames while Gateway API handles new ones.

```
┌────────────────────────────────────────────────────────────┐
│                    Load Balancer                           │
└──────────────┬──────────────────────┬──────────────────────┘
               │                      │
    ┌──────────▼──────────┐  ┌────────▼────────┐
    │  NGINX Ingress      │  │  Envoy Gateway  │
    │                     │  │                 │
    │  - api.example.com  │  │  - new.example.com
    │  - app.example.com  │  │  - *.example.com
    └─────────────────────┘  └─────────────────┘
```

**Use case**: Production migration where you move gradually.

### Pattern 3: Traffic Splitting via HTTPRoute

Use Gateway API's native weighted routing to split traffic between old and new backends during migration.

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: my-app-migration
spec:
  parentRefs:
  - name: my-gateway
  hostnames:
  - app.example.com
  rules:
  - backendRefs:
    - name: my-app-old    # Ingress NGINX backend
      port: 80
      weight: 90          # 90% to old
    - name: my-app-new    # Gateway API backend
      port: 8080
      weight: 10          # 10% to new
```

**Use case**: Gradual traffic shift with ability to rollback via weight adjustment.

### Pattern 4: New Routes First

Deploy all NEW routes via Gateway API while keeping Ingress NGINX for existing routes. This builds confidence and spreads workload.

```
Ingress NGINX:  legacy routes (existing traffic)
Gateway API:    new routes (new services, new domains)
```

**Use case**: Organizations adding new services while preserving old ones.

## Architecture Diagram

### Complete Migration Architecture

```
                              ┌─────────────────────────────────┐
                              │         DNS Provider             │
                              │   (TTL set to 60 seconds)        │
                              └───────────────┬─────────────────┘
                                              │
                          ┌───────────────────┼───────────────────┐
                          │                   │                   │
                     ┌────▼────┐        ┌────▼────┐        ┌────▼────┐
                     │ Zone A  │        │ Zone B  │        │ Zone C  │
                     │ *.com   │        │ *.io    │        │ *.net   │
                     └────┬────┘        └────┬────┘        └────┬────┘
                          │                   │                   │
          ┌───────────────┼───────────────────┼───────────────────┤
          │               │                   │                   │
    ┌─────▼─────┐    ┌─────▼─────┐    ┌─────▼─────┐    ┌─────▼─────┐
    │ Ingress   │    │  Gateway  │    │  Ingress  │    │  Gateway  │
    │ NGINX     │    │  API      │    │  NGINX    │    │  API      │
    │ (existing)│    │ (new)     │    │ (existing)│    │ (new)     │
    └─────┬─────┘    └─────┬─────┘    └─────┬─────┘    └─────┬─────┘
          │               │               │               │
    ┌─────▼─────┐    ┌─────▼─────┐    ┌─────▼─────┐    ┌─────▼─────┐
    │ Old Apps  │    │ New Apps  │    │ Old Apps  │    │ New Apps  │
    └───────────┘    └───────────┘    └───────────┘    └───────────┘
```

## Critical Rules

### NEVER Do This

```
NEVER configure the same hostname + path in BOTH Ingress AND HTTPRoute simultaneously.
```

Why? Both controllers would receive the request and could respond differently, causing:
- Inconsistent responses
- Random routing failures
- Debugging nightmares

### Always Do This

1. **Migrate one hostname at a time** - Don't migrate multiple hostnames at once
2. **Test before DNS cutover** - Verify Gateway API responses match Ingress
3. **Keep Ingress running** - Keep the old controller running for 24h minimum after cutover
4. **Monitor closely** - Watch error rates after any DNS change

## Shared Load Balancer Configuration

Both controllers can share the same external load balancer IP:

```
                    ┌─────────────────────────┐
                    │    Cloud Load Balancer   │
                    │   (Single IP / Endpoint) │
                    └───────────┬─────────────┘
                                │
              ┌─────────────────┼─────────────────┐
              │                 │                 │
        ┌─────▼─────┐    ┌─────▼─────┐    ┌─────▼─────┐
        │ NGINX     │    │  Envoy    │    │  Other    │
        │ Ingress   │    │  Gateway  │    │  Backend  │
        │ :80/:443  │    │  :80/:443 │    │  Services │
        └───────────┘    └───────────┘    └───────────┘
```

In this setup:
- Load balancer sends traffic to multiple targets
- Each target receives relevant traffic based on Kubernetes Service configuration
- Use `traffic.kubernetes.io/` annotation or similar mechanism to route correctly

**Note**: This requires careful configuration of both controllers to avoid conflicts.

## Verifying Coexistence

### Check Both Controllers Running

```bash
# Ingress NGINX
kubectl get deployment -n ingress-nginx
kubectl get pods -n ingress-nginx

# Envoy Gateway
kubectl get deployment -n gateway-system
kubectl get pods -n gateway-system
```

### Check No Conflicts

```bash
# Verify no overlapping hostname+path
# If using same hostname, verify only ONE controller has the HTTPRoute or Ingress

# Check Ingress
kubectl get ingress -A -o jsonpath='{range .items[*]}{.metadata.namespace}{"/"}{.metadata.name}{": host="}{.spec.rules[*].host}{"\n"}{end}'

# Check HTTPRoute
kubectl get httproute -A -o jsonpath='{range .items[*]}{.metadata.namespace}{"/"}{.metadata.name}{": host="}{.spec.hostnames[*]}{"\n"}{end}'
```

### Test Both Endpoints

```bash
# Get both IPs
INGRESS_IP=$(kubectl get svc ingress-nginx-controller -n ingress-nginx -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
GATEWAY_IP=$(kubectl get gateway my-gateway -n gateway-system -o jsonpath='{.status.addresses[0].value}')

# Test Ingress
curl -sk https://$INGRESS_IP -H "Host: app.example.com" | head -c 200

# Test Gateway
curl -sk https://$GATEWAY_IP -H "Host: app.example.com" | head -c 200

# Compare - should be identical
```

## Transition Process

```
┌─────────────────────────────────────────────────────────────────┐
│  Step 1: Start both controllers                                  │
│  - Ingress NGINX: existing deployment                            │
│  - Envoy Gateway: new deployment, different IP                  │
│  - Test Gateway API directly (bypass DNS)                       │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│  Step 2: Create Gateway and HTTPRoutes                           │
│  - Create Gateway resource                                       │
│  - Convert Ingress -> HTTPRoute                                  │
│  - Add ReferenceGrants as needed                                │
│  - Run both for same hostname (different paths or test IPs)      │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│  Step 3: Parallel validation                                     │
│  - Compare responses between controllers                        │
│  - Fix any behavioral differences                                │
│  - Load test both endpoints                                      │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│  Step 4: DNS cutover (Gateway IP)                               │
│  - Update DNS to point to Gateway IP                             │
│  - Monitor for 30 minutes                                        │
│  - Ingress NGINX still running but not in DNS                    │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│  Step 5: Observation period                                     │
│  - Keep Ingress NGINX running for 24-48 hours                   │
│  - Monitor for issues                                           │
│  - Can rollback by reverting DNS                                 │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│  Step 6: Decommission Ingress NGINX                              │
│  - After 24-48 hours clean operation                            │
│  - Delete Ingress resources                                      │
│  - Remove Helm release                                          │
└─────────────────────────────────────────────────────────────────┘
```

## Rollback During Coexistence

If issues arise after DNS cutover:

```bash
# 1. Revert DNS to original Ingress IP
# At your DNS provider, point records back to Ingress IP

# 2. Verify traffic reverted
dig +short app.example.com
# Should show Ingress IP

# 3. HTTPRoutes still exist but aren't receiving traffic
# Investigate and fix issues

# 4. When ready, update DNS again to Gateway IP
```

---

## Next Steps

- [Learn about Traffic Splitting](09-TRAFFIC-SPLITTING.md)
- [Review Health Verification](10-HEALTH-VERIFICATION.md)
- [See Decommission Process](12-DECOMMISSION-INGRESS.md)
# Traffic Splitting with Gateway API

## Overview

Gateway API provides native support for traffic splitting through weighted backend references. This enables canary deployments, blue-green deployments, and A/B testing without external tools or annotations.

## Weighted Routing

The `backendRefs` field in HTTPRoute rules supports a `weight` attribute for traffic distribution:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: my-app
spec:
  parentRefs:
  - name: my-gateway
  hostnames:
  - app.example.com
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
    backendRefs:
    - name: my-app-v1
      port: 8080
      weight: 90    # 90% to v1
    - name: my-app-v2
      port: 8080
      weight: 10    # 10% to v2
```

### How Weighting Works

- **Weights are relative, not percentages** - they don't need to sum to 100
- **Default weight is 1** if not specified
- A single backend with no weight specified = 100% traffic

### Examples

| Weights | Actual Split |
|---------|--------------|
| 90, 10 | ~90% / ~10% |
| 1, 1 | 50% / 50% |
| 1, 9 | ~10% / ~90% |
| 100, 0 | 100% to first |
| 0, 100 | 100% to second |

## Canary Deployment

Progressively shift traffic from stable to canary:

### Phase 1: Initial Smoke Test (5% canary)

```yaml
rules:
- backendRefs:
  - name: my-app-stable
    port: 8080
    weight: 95
  - name: my-app-canary
    port: 8080
    weight: 5
```

### Phase 2: Expanded Validation (25% canary)

```yaml
rules:
- backendRefs:
  - name: my-app-stable
    port: 8080
    weight: 75
  - name: my-app-canary
    port: 8080
    weight: 25
```

### Phase 3: Equal Split (50% canary)

```yaml
rules:
- backendRefs:
  - name: my-app-stable
    port: 8080
    weight: 50
  - name: my-app-canary
    port: 8080
    weight: 50
```

### Phase 4: Full Rollout (100% canary)

```yaml
rules:
- backendRefs:
  - name: my-app-stable
    port: 8080
    weight: 0    # No traffic
  - name: my-app-canary
    port: 8080
    weight: 100
```

### Phase 5: Remove Stable (Cleanup)

```yaml
rules:
- backendRefs:
  - name: my-app-canary
    port: 8080
    # No weight = 100%
```

## Blue-Green Deployment

Instant switch between versions:

### Step 1: Deploy Green (0% traffic)

```yaml
rules:
- backendRefs:
  - name: my-app-blue    # Current production
    port: 8080
    weight: 100
  - name: my-app-green   # New version, 0%
    port: 8080
    weight: 0
```

### Step 2: Test Green (isolated)

Test green directly before sending any traffic:

```bash
# Get green service endpoint
kubectl get svc my-app-green -o jsonpath='{.spec.clusterIP}'

# Test directly
curl -H "Host: app.example.com" http://<green-cluster-ip>/health
```

### Step 3: Cut Over (100% green)

```yaml
rules:
- backendRefs:
  - name: my-app-blue
    port: 8080
    weight: 0    # No traffic
  - name: my-app-green
    port: 8080
    weight: 100  # All traffic
```

### Step 4: Rollback (instant)

If issues arise, swap weights back:

```yaml
rules:
- backendRefs:
  - name: my-app-blue
    port: 8080
    weight: 100  # Back to blue
  - name: my-app-green
    port: 8080
    weight: 0    # No traffic
```

## Header-Based Routing (A/B Testing)

Route specific users to new versions:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: my-app-ab
spec:
  parentRefs:
  - name: my-gateway
  hostnames:
  - app.example.com
  rules:
  # Route traffic with X-Canary: always header to v2
  - matches:
    - headers:
      - type: Exact
        name: X-Canary
        value: always
    backendRefs:
    - name: my-app-v2
      port: 8080
  # All other traffic to v1
  - backendRefs:
    - name: my-app-v1
      port: 8080
```

### Test with curl

```bash
# Route to v2
curl -H "Host: app.example.com" -H "X-Canary: always" https://gateway-ip/

# Route to v1
curl -H "Host: app.example.com" https://gateway-ip/
```

### Cookie-Based Routing

```yaml
rules:
- matches:
  - headers:
    - type: Exact
      name: Cookie
      value: "version=beta"
  backendRefs:
  - name: my-app-beta
    port: 8080
- backendRefs:
  - name: my-app-stable
    port: 8080
```

## Traffic Mirroring (Request Mirror)

Mirror requests to canary for shadow testing while production serves all traffic:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: my-app-mirror
spec:
  parentRefs:
  - name: my-gateway
  hostnames:
  - app.example.com
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
    filters:
    # Mirror all requests to canary
    - type: RequestMirror
      requestMirror:
        backendRef:
          name: my-app-canary
          port: 8080
    # Serve all responses from stable
    backendRefs:
    - name: my-app-stable
      port: 8080
```

### How Mirroring Works

- **Requests are duplicated** - original goes to stable, copy goes to canary
- **Only responses from stable are returned to client**
- **Canary receives requests but cannot affect responses**
- Useful for validating new version under real load without affecting users

### Mirroring with Percentage

Gateway API mirrors ALL requests by default. For percentage-based mirroring:

```yaml
# Use weights to control percentage
rules:
- matches:
  - path:
      type: PathPrefix
      value: /
    filters:
    - type: RequestMirror
      requestMirror:
        backendRef:
          name: my-app-canary
          port: 8080
    backendRefs:
    - name: my-app-stable
      port: 8080
      weight: 90
    - name: my-app-canary
      port: 8080
      weight: 10
```

**Note**: The RequestMirror filter still mirrors all requests, but you can use weighted backends for actual traffic distribution. The mirror receives a copy of each request regardless of weights.

## URL Rewrite with Traffic Splitting

Combine path rewriting with traffic splitting:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: my-app-rewrite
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
    # Rewrite /v1 to /api/v1 for all backends
    - type: URLRewrite
      urlRewrite:
        path:
          type: ReplacePrefixMatch
          replacePrefixMatch: /api
    backendRefs:
    - name: my-app-v1-stable
      port: 8080
      weight: 95
    - name: my-app-v2-canary
      port: 8080
      weight: 5
```

## Complete Canary Example

### Manifest: canary-deployment.yaml

```yaml
# Canary HTTPRoute - starts at 5% canary
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: my-app-canary
  namespace: default
spec:
  parentRefs:
  - name: my-gateway
    namespace: gateway-system
  hostnames:
  - app.example.com
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
    backendRefs:
    # Stable version - 95%
    - name: my-app-v1
      port: 8080
      weight: 95
    # Canary version - 5%
    - name: my-app-v2
      port: 8080
      weight: 5
```

### Increment Canary Weight Script

```bash
#!/bin/bash
# increase-canary.sh - Increase canary traffic

CURRENT_WEIGHT=${1:-5}
NEW_WEIGHT=$((CURRENT_WEIGHT + 20))
if [ $NEW_WEIGHT -gt 100 ]; then
  NEW_WEIGHT=100
fi

echo "Increasing canary to ${NEW_WEIGHT}%..."

kubectl patch httproute my-app-canary -n default \
  --type=json \
  -p='[{"op": "replace", "path": "/spec/rules/0/backendRefs/1/weight", "value": '$NEW_WEIGHT'}]'

echo "Canary weight is now ${NEW_WEIGHT}%"
```

### Rollback Script

```bash
#!/bin/bash
# rollback-canary.sh - Complete rollback to stable

echo "Rolling back to stable version..."

kubectl patch httproute my-app-canary -n default \
  --type=json \
  -p='[{"op": "replace", "path": "/spec/rules/0/backendRefs/0/weight", "value": 100}, {"op": "replace", "path": "/spec/rules/0/backendRefs/1/weight", "value": 0}]'

echo "All traffic routed to stable version"
```

## Testing Traffic Split

### curl Loop for Load Testing

```bash
#!/bin/bash
# test-traffic.sh - Test traffic distribution

GATEWAY_IP=$1
ITERATIONS=${2:-100}

echo "Sending $ITERATIONS requests to $GATEWAY_IP..."

v1_count=0
v2_count=0

for i in $(seq 1 $ITERATIONS); do
  response=$(curl -sk -H "Host: app.example.com" https://$GATEWAY_IP/ | grep -o "version.*" | head -1)
  if [[ "$response" == *"v1"* ]]; then
    ((v1_count++))
  else
    ((v2_count++))
  fi
done

echo "v1: $v1_count ($((v1_count * 100 / ITERATIONS))%)"
echo "v2: $v2_count ($((v2_count * 100 / ITERATIONS))%)"
```

### Monitor Real-Time

```bash
# Watch HTTPRoute status
watch -n 5 'kubectl get httproute my-app-canary -o yaml | grep -A5 status'

# Watch envoy stats (if using Envoy Gateway)
kubectl exec -n gateway-system deploy/envoy-gateway -- curl -s localhost:9901/stats | grep backend
```

## Notes

- **Weight changes are instant** - no gradual shift, immediate traffic redistribution
- **No connection draining** - weight change immediately affects new connections
- **Existing connections persist** - long-lived connections may continue to old backend
- **For zero-downtime weight changes**, ensure your application handles connection cleanup gracefully

---

## Next Steps

- [Health Verification](10-HEALTH-VERIFICATION.md)
- [See Migration Strategy](06-MIGRATION-STRATEGY.md)
- [Review Decommission Process](12-DECOMMISSION-INGRESS.md)
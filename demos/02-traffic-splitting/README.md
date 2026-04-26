# Demo 02: Traffic Splitting with Weighted Canary

## Overview

This demo shows how to progressively shift traffic from stable to canary using Gateway API weights.

## Scenario

- Stable version: v1 (90% of traffic)
- Canary version: v2 (10% of traffic)
- Gradually increase canary weight to 100%

## Step-by-Step

### 1. Deploy Stable and Canary Versions

```bash
# Deploy stable version
kubectl apply -f manifests/07-canary-deployment.yaml

# Verify both deployments running
kubectl get pods -l app=my-app
```

### 2. Create Canary HTTPRoute

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: my-app-canary
spec:
  parentRefs:
  - name: my-gateway
  hostnames:
  - my-app.example.com
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
    backendRefs:
    - name: my-app-v1
      port: 8080
      weight: 90
    - name: my-app-v2
      port: 8080
      weight: 10
```

```bash
kubectl apply -f httproute-canary.yaml
```

### 3. Test Traffic Distribution

Run the traffic test script:

```bash
./test-traffic.sh <gateway-ip> 100
```

Expected output:
```
v1: ~90 (90%)
v2: ~10 (10%)
```

### 4. Increase Canary Weight

```bash
# Increase to 25%
kubectl patch httproute my-app-canary --type=json \
  -p='[{"op": "replace", "path": "/spec/rules/0/backendRefs/1/weight", "value": 25}]'

# Verify with traffic test
./test-traffic.sh <gateway-ip> 100
```

### 5. Continue Until 100%

Progress through phases: 5% → 25% → 50% → 75% → 100%

### 6. Remove Canary from Route

Once v2 is stable at 100%:

```bash
# Remove canary backend
kubectl patch httproute my-app-canary --type=json \
  -p='[{"op": "replace", "path": "/spec/rules/0/backendRefs", "value": [{"name": "my-app-v2", "port": 8080}]}]'
```

## Files

- `httproute-canary.yaml` - Canary HTTPRoute with weighted backends
- `test-traffic.sh` - Script to test traffic distribution

## Cleanup

```bash
kubectl delete httproute my-app-canary
kubectl delete -f manifests/07-canary-deployment.yaml
```
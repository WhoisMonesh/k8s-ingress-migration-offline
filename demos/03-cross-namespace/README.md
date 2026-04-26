# Demo 03: Cross-Namespace Routing with ReferenceGrant

## Overview

This demo shows how to allow a HTTPRoute in one namespace to reference a backend service in another namespace.

## Scenario

- Frontend namespace: has HTTPRoute
- Backend namespace: has the backend service
- HTTPRoute needs ReferenceGrant to access backend service

## Step-by-Step

### 1. Create Namespaces

```bash
kubectl create namespace frontend
kubectl create namespace backend
```

### 2. Deploy Backend Service

```yaml
# backend-svc.yaml
apiVersion: v1
kind: Service
metadata:
  name: backend-service
  namespace: backend
spec:
  selector:
    app: backend
  ports:
  - port: 8080
    targetPort: 8080
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backend
  namespace: backend
spec:
  replicas: 2
  selector:
    matchLabels:
      app: backend
  template:
    metadata:
      labels:
        app: backend
    spec:
      containers:
      - name: backend
        image: nginx:1.25
        ports:
        - containerPort: 8080
```

```bash
kubectl apply -f backend-svc.yaml
```

### 3. Create HTTPRoute in Frontend Namespace

```yaml
# frontend-httproute.yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: frontend-route
  namespace: frontend
spec:
  parentRefs:
  - name: my-gateway
  hostnames:
  - api.example.com
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /api
    backendRefs:
    - name: backend-service    # References service in different namespace
      namespace: backend
      port: 8080
```

```bash
kubectl apply -f frontend-httproute.yaml

# This will fail without ReferenceGrant!
kubectl get httproute frontend-route -n frontend
# Check conditions - Accepted=False because of cross-namespace reference
```

### 4. Create ReferenceGrant

```yaml
# reference-grant.yaml
apiVersion: gateway.networking.k8s.io/v1
kind: ReferenceGrant
metadata:
  name: allow-frontend-to-backend
  namespace: backend
spec:
  from:
  - group: gateway.networking.k8s.io
    kind: HTTPRoute
    namespace: frontend
  to:
  - group: ""
    kind: Service
    name: backend-service
```

```bash
kubectl apply -f reference-grant.yaml

# Now verify HTTPRoute is accepted
kubectl get httproute frontend-route -n frontend
```

### 5. Verify Communication

```bash
# Test from within cluster
kubectl run test --rm -it --image=curlimages/curl -n frontend -- \
  curl -H "Host: api.example.com" http://my-gateway-gateway-system/api

# Or test via Gateway IP
GATEWAY_IP=$(kubectl get gateway my-gateway -n gateway-system -o jsonpath='{.status.addresses[0].value}')
curl -H "Host: api.example.com" http://$GATEWAY_IP/api
```

## Files

- `frontend-httproute.yaml` - HTTPRoute that references cross-namespace service
- `backend-svc.yaml` - Backend service in separate namespace
- `reference-grant.yaml` - Permission for cross-namespace reference

## Key Points

1. **ReferenceGrant is directional** - it grants permission FROM a namespace TO a namespace
2. **ReferenceGrant must be in the target namespace** (where the service is)
3. **Without ReferenceGrant, HTTPRoute will not be Accepted**

## Cleanup

```bash
kubectl delete -f frontend-httproute.yaml
kubectl delete -f reference-grant.yaml
kubectl delete -f backend-svc.yaml
kubectl delete namespace frontend
kubectl delete namespace backend
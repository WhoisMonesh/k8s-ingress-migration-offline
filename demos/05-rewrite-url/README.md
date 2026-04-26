# Demo 05: URL Rewrite with Path Prefix Replacement

## Overview

This demo shows how to use the URLRewrite filter to modify request paths before forwarding to backend.

## Scenario

- Client requests: `/v1/api/users`
- Backend expects: `/api/users`
- Rewrite `/v1` to `/api`

## Step-by-Step

### 1. Create Application

```yaml
# app.yaml - Backend expects /api paths
apiVersion: v1
kind: Service
metadata:
  name: my-app
spec:
  selector:
    app: my-app
  ports:
  - port: 8080
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: my-app
spec:
  replicas: 2
  selector:
    matchLabels:
      app: my-app
  template:
    metadata:
      labels:
        app: my-app
    spec:
      containers:
      - name: app
        image: nginx:1.25
        ports:
        - containerPort: 8080
```

```bash
kubectl apply -f app.yaml
```

### 2. Create HTTPRoute with URLRewrite

```yaml
# httproute-rewrite.yaml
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
    # Replace /v1 prefix with /api
    - type: URLRewrite
      urlRewrite:
        path:
          type: ReplacePrefixMatch
          replacePrefixMatch: /api
    backendRefs:
    - name: my-app
      port: 8080
```

```bash
kubectl apply -f httproute-rewrite.yaml
```

### 3. Test URL Rewrite

```bash
# Get Gateway IP
GATEWAY_IP=$(kubectl get gateway my-gateway -o jsonpath='{.status.addresses[0].value}')

# Request with /v1 prefix - should be rewritten to /api
curl -H "Host: app.example.com" http://$GATEWAY_IP/v1/api/users

# Backend receives: /api/users (not /v1/api/users)
```

### 4. Compare with and without Rewrite

You can also use header-based routing to compare:

```yaml
rules:
# Version with rewrite
- matches:
  - headers:
    - type: Exact
      name: X-API-Version
      value: v2
  filters:
  - type: URLRewrite
    urlRewrite:
      path:
        type: ReplacePrefixMatch
        replacePrefixMatch: /api
  backendRefs:
  - name: my-app-v2
    port: 8080
# Version without rewrite (original)
- backendRefs:
  - name: my-app-v1
    port: 8080
```

## More Complex Rewrite Examples

### Multiple Path Segments

```yaml
filters:
- type: URLRewrite
  urlRewrite:
    path:
      type: ReplacePrefixMatch
      replacePrefixMatch: /api/v2
```

Request `/v1/users` → Backend receives `/api/v2/users`

### Complete Path Replacement

```yaml
filters:
- type: URLRewrite
  urlRewrite:
    hostname: api-new.example.com
    path:
      type: ReplacePrefixMatch
      replacePrefixMatch: /new-api
```

This can also change the hostname via `hostname` field.

## Files

- `httproute-rewrite.yaml` - HTTPRoute with URLRewrite filter

## Cleanup

```bash
kubectl delete -f httproute-rewrite.yaml
kubectl delete -f app.yaml
```
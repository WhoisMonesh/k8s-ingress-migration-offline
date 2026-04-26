# Demo 01: Basic Migration - Ingress to HTTPRoute

## Overview

This demo shows the simplest case: migrating a basic Ingress to Gateway API HTTPRoute.

## Prerequisites

- Kubernetes 1.26+
- Gateway API CRDs installed
- Envoy Gateway deployed

## Step-by-Step

### 1. Review the Sample Ingress

```yaml
# before-ingress.yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: basic-app
  annotations:
    nginx.ingress.kubernetes.io/ssl-redirect: "true"
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - basic.example.com
    secretName: basic-tls
  rules:
  - host: basic.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: basic-app
            port:
              number: 80
```

### 2. Deploy the Sample Ingress

```bash
kubectl apply -f before-ingress.yaml

# Verify
kubectl get ingress basic-app
```

### 3. Use ingress2gateway to Convert

```bash
ingress2gateway print --input-file before-ingress.yaml --providers=ingress-nginx > after-httproute.yaml

# Review the output
cat after-httproute.yaml
```

### 4. Deploy the Gateway and HTTPRoute

```bash
# First, create the Gateway
kubectl apply -f - <<EOF
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: basic-gateway
  namespace: default
spec:
  gatewayClassName: envoy-gateway
  listeners:
  - name: https
    hostname: basic.example.com
    port: 443
    protocol: HTTPS
    tls:
      certificateRefs:
      - name: basic-tls
  - name: http
    hostname: basic.example.com
    port: 80
    protocol: HTTP
EOF

# Then apply the HTTPRoute
kubectl apply -f after-httproute.yaml

# Verify
kubectl get gateway basic-gateway
kubectl get httproute
```

### 5. Validate the Migration

```bash
# Check Gateway status
kubectl describe gateway basic-gateway

# Check HTTPRoute status
kubectl describe httproute basic-app-route

# Test direct endpoint
GATEWAY_IP=$(kubectl get gateway basic-gateway -o jsonpath='{.status.addresses[0].value}')
curl -vk -H "Host: basic.example.com" https://$GATEWAY_IP/
```

### 6. DNS Cutover

Update DNS to point to the Gateway IP:

```bash
# Get Gateway IP
GATEWAY_IP=$(kubectl get gateway basic-gateway -o jsonpath='{.status.addresses[0].value}')
echo "Update DNS A record for basic.example.com to: $GATEWAY_IP"
```

## Files

- `before-ingress.yaml` - Original Ingress NGINX configuration
- `after-httproute.yaml` - Converted Gateway API configuration

## Cleanup

```bash
kubectl delete -f before-ingress.yaml
kubectl delete -f after-httproute.yaml
kubectl delete gateway basic-gateway
```
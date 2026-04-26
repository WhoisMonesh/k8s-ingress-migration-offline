# Demo 04: TLS Termination with Gateway API

## Overview

This demo shows how to configure HTTPS with TLS termination using Gateway API.

## Scenario

- HTTPS on port 443 with TLS termination
- HTTP on port 80 that redirects to HTTPS
- Certificate from a Kubernetes Secret

## Step-by-Step

### 1. Create TLS Secret

```bash
# Create a self-signed certificate for testing
kubectl create secret tls tls-secret \
  --cert=tls.crt \
  --key=tls.key \
  -n default
```

Or use cert-manager to manage certificates automatically.

### 2. Create Gateway with TLS

```yaml
# gateway-tls.yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: tls-gateway
  namespace: default
spec:
  gatewayClassName: envoy-gateway
  listeners:
  # HTTPS listener with TLS termination
  - name: https
    hostname: tls.example.com
    port: 443
    protocol: HTTPS
    tls:
      certificateRefs:
      - name: tls-secret
        kind: Secret
  # HTTP listener that redirects to HTTPS
  - name: http
    hostname: tls.example.com
    port: 80
    protocol: HTTP
```

```bash
kubectl apply -f gateway-tls.yaml
```

### 3. Create HTTPRoute with HTTP Redirect

```yaml
# httproute-redirect.yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: tls-route
  namespace: default
spec:
  parentRefs:
  - name: tls-gateway
    sectionName: http
  hostnames:
  - tls.example.com
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
    filters:
    - type: RequestRedirect
      requestRedirect:
        scheme: https
        statusCode: 301
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: tls-route-https
  namespace: default
spec:
  parentRefs:
  - name: tls-gateway
    sectionName: https
  hostnames:
  - tls.example.com
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
    backendRefs:
    - name: my-app
      port: 8080
```

```bash
kubectl apply -f httproute-redirect.yaml
```

### 4. Test TLS Termination

```bash
# Get Gateway IP
GATEWAY_IP=$(kubectl get gateway tls-gateway -o jsonpath='{.status.addresses[0].value}')

# Test HTTP -> HTTPS redirect
curl -vk -H "Host: tls.example.com" http://$GATEWAY_IP/
# Should show 301 redirect to https://

# Test HTTPS directly
curl -vk -H "Host: tls.example.com" https://$GATEWAY_IP/
# Should show successful response
```

### 5. Verify TLS Certificate

```bash
# Check certificate is being served
echo | openssl s_client -connect $GATEWAY_IP:443 -servername tls.example.com 2>/dev/null | openssl x509 -text -noout | grep -E "Subject:|Issuer:|Not Before:|Not After:"

# Or in browser, navigate to https://tls.example.com
```

## TLS Modes in Gateway API

### Passthrough
```yaml
tls:
  mode: Passthrough
  # No certificateRefs - traffic passes through unencrypted
```

### Terminate (shown above)
```yaml
tls:
  mode: Terminate
  certificateRefs:
  - name: my-cert
```

### Origination
```yaml
tls:
  mode: Terminate
  certificateRefs:
  - name: my-cert
  # Then Gateway originates TLS to backend
```

## Files

- `gateway-tls.yaml` - Gateway with HTTPS and HTTP listeners
- `httproute-redirect.yaml` - HTTPRoutes for traffic routing

## Cleanup

```bash
kubectl delete -f gateway-tls.yaml
kubectl delete -f httproute-redirect.yaml
kubectl delete secret tls-secret
```
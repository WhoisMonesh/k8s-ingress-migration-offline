# Health Verification and Monitoring

## Overview

Proper validation during migration ensures zero downtime. This guide covers pre-migration checks, post-migration monitoring, and troubleshooting.

## Pre-Migration Validation

### 1. Verify Kubernetes Version

Gateway API v1.5.0 requires Kubernetes 1.26+:

```bash
kubectl version --short
# Client: v1.31.0
# Server: v1.30.0  <-- Must be >= 1.26 for v1.5
```

### 2. Check Prerequisites Script

```bash
./manifests/00-prerequisites.sh

# Expected output:
# - kubectl version >= 1.26
# - Gateway API CRDs not installed yet
# - cluster-admin access confirmed
```

### 3. Verify Gateway API CRDs Installed

```bash
kubectl get crd | grep gateway
# Should show:
# gatewayclasses.gateway.networking.k8s.io
# gateways.gateway.networking.k8s.io
# httproutes.gateway.networking.k8s.io
# referencegrants.gateway.networking.k8s.io
# grpcroutes.gateway.networking.k8s.io
# tcproutes.gateway.networking.k8s.io
# tlsroutes.gateway.networking.k8s.io
```

## Gateway API Status Checks

### Check GatewayClass Status

```bash
kubectl get gatewayclass

# Expected output:
# NAME             CONTROLLER                    ACCEPTED   AGE
# envoy-gateway     gateway.envoyproxy.io/...     True       10m
```

If not Accepted:

```bash
kubectl describe gatewayclass envoy-gateway
# Look for conditions and reasons
```

### Check Gateway Status

```bash
kubectl get gateway -A -o wide

# Or with more detail:
kubectl get gateway -o jsonpath='{range .items[*]}{.metadata.namespace}{"/"}{.metadata.name}: Accepted={.status.conditions[?(@.type=="Accepted")].status}, Programmed={.status.conditions[?(@.type=="Programmed")].status}{"\n"}{end}'
```

### Gateway Acceptance Check Command

```bash
# One-liner for all gateways
kubectl get gateway -A -o jsonpath='{range .items[*]}{.metadata.namespace}:{.metadata.name} - Accepted={.status.conditions[?(@.type=="Accepted")].status}, Programmed={.status.conditions[?(@.type=="Programmed")].status}{"\n"}{end}'
```

### Describe Gateway for Details

```bash
kubectl describe gateway my-gateway -n gateway-system

# Look for:
# - Listener statuses (should be Accepted)
# - Address assignment (should have external IP)
# - Conditions: Accepted=True, Programmed=True
```

## HTTPRoute Status Checks

### Check All HTTPRoutes

```bash
kubectl get httproute -A -o wide

# With status conditions:
kubectl get httproute -o jsonpath='{range .items[*]}{.metadata.namespace}/{.metadata.name}: Accepted={.status.parents[0].conditions[?(@.type=="Accepted")].status}, ResolvedRefs={.status.parents[0].conditions[?(@.type=="ResolvedRefs")].status}{"\n"}{end}'
```

### HTTPRoute Acceptance and ResolvedRefs

```bash
kubectl get httproute -o jsonpath='{range .items[*]}{.metadata.name}:
  Accepted=${.status.parents[0].conditions[?(@.type=="Accepted")].status}
  ResolvedRefs=${.status.parents[0].conditions[?(@.type=="ResolvedRefs")].status}
{end}'
```

### Describe HTTPRoute

```bash
kubectl describe httproute my-app-route

# Check:
# - Parent ref status (Gateway reference valid)
# - Route conditions (Accepted, ResolvedRefs)
# - Any error messages
```

## Validation Checklist

### Pre-DNS-Cutover Checklist

- [ ] `kubectl get gatewayclass` shows Accepted=True
- [ ] `kubectl get gateway` shows Accepted=True, Programmed=True
- [ ] Gateway has external IP assigned (`status.addresses`)
- [ ] All HTTPRoutes show Accepted=True in status
- [ ] All HTTPRoutes show ResolvedRefs=True (references resolved)
- [ ] Hostnames in HTTPRoutes match Gateway listeners
- [ ] Backend services exist with correct ports
- [ ] ReferenceGrants created for cross-namespace refs
- [ ] TLS certificates exist and are valid

### Direct Endpoint Testing

Before DNS cutover, test Gateway endpoint directly:

```bash
# Get Gateway external IP
GATEWAY_IP=$(kubectl get gateway my-gateway -n gateway-system -o jsonpath='{.status.addresses[0].value}')
echo "Testing Gateway at: $GATEWAY_IP"

# Test HTTPS
curl -vk https://$GATEWAY_IP -H "Host: app.example.com" -I

# Compare with Ingress endpoint
INGRESS_IP=$(kubectl get ingress my-app -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
echo "Comparing with Ingress at: $INGRESS_IP"

curl -vk https://$INGRESS_IP -H "Host: app.example.com" -I

# Responses should be identical
```

## Post-Migration Monitoring

### Error Rate Monitoring

```bash
# Check for 5xx errors
watch 'kubectl logs -n gateway-system deploy/envoy-gateway --tail=100 | grep -i "500\|502\|503\|504\|error"'

# Or use Prometheus query:
# sum(rate(envoy_http_downstream_cx_total{code="5xx"}[5m])) / sum(rate(envoy_http_downstream_cx_total[5m])) * 100
```

### Latency Monitoring

```bash
# Check Envoy stats for latency
kubectl exec -n gateway-system deploy/envoy-gateway -- curl -s localhost:9901/stats | grep downstream_cx_length_ms

# Or via Prometheus:
# histogram_quantile(0.95, sum(rate(envoy_http_downstream_cx_length_ms_bucket[5m])) by (le)) / 1000
```

### TLS Handshake Monitoring

```bash
# Check for TLS errors
kubectl logs -n gateway-system deploy/envoy-gateway --tail=500 | grep -i "tls\|ssl\|certificate\|handshake"

# Verify gateway certificate
kubectl get secret <cert-name> -o yaml | base64 -d | openssl x509 -text -noout | grep -E "Subject:|Not Before|Not After|Serial"
```

## DNS Cutover Monitoring

### After DNS Change

```bash
# Verify DNS propagated
dig +short app.example.com
# Should return Gateway IP

# Or for more detail:
dig +trace app.example.com

# Check multiple resolvers:
for ns in 8.8.8.8 1.1.1.1; do echo "NS: $ns"; dig +short @$ns app.example.com; done
```

### 30-Minute Observation Window

Monitor for at least 30 minutes after DNS cutover:

```bash
# Watch error rates
watch -n 10 'kubectl get pods -n gateway-system && kubectl logs -n gateway-system deploy/envoy-gateway --tail=20'

# Check HTTPRoute conditions
watch -n 30 'kubectl get httproute -o wide'

# Monitor backend health
for pod in $(kubectl get pods -n default -l app=my-app -o jsonpath='{.items[*].metadata.name}'); do
  echo "Pod: $pod"
  kubectl logs -n default $pod --tail=5
done
```

## Envoy Gateway Specific Checks

### Check Envoy Gateway Pods

```bash
# All pods should be Running
kubectl get pods -n gateway-system

# Logs should be clean
kubectl logs -n gateway-system deploy/envoy-gateway --tail=100 | grep -v "^$"
```

### Check Envoy Configuration

```bash
# Get Envoy xDS configuration
kubectl exec -n gateway-system deploy/envoy-gateway -- curl -s localhost:9901/config_dump | head -100

# Check routes
kubectl exec -n gateway-system deploy/envoy-gateway -- curl -s localhost:9901/routes | jq .
```

### Envoy Admin Operations

```bash
# Port forward to Envoy admin
kubectl port-forward -n gateway-system deploy/envoy-gateway 9901:9901

# In another terminal, check:
curl http://localhost:9901/stats
curl http://localhost:9901/clusters
curl http://localhost:9901/routes
```

## Rollback Triggers

### When to Rollback

| Condition | Threshold | Action |
|-----------|-----------|--------|
| HTTP 5xx errors | > 1% | Investigate or rollback |
| Latency spike | > 50% increase | Investigate or rollback |
| TLS handshake failures | > 0.1% | Investigate or rollback |
| Backend unreachable | Any | Fix or rollback |

### Rollback Procedure

```bash
# 1. Revert DNS to original Ingress IP
# At DNS provider, point records back to Ingress IP

# 2. Verify DNS reverted
dig +short app.example.com
# Should show Ingress IP, not Gateway IP

# 3. Monitor Ingress receiving traffic
kubectl logs -n ingress-nginx deployment/ingress-nginx-controller --tail=100 | grep app.example.com

# 4. Keep Ingress NGINX running for investigation
# HTTPRoutes can remain deployed but are not receiving traffic
```

## Common Issues and Fixes

### Issue: Gateway Not Accepted

**Cause**: GatewayClass not found or invalid

**Fix**:
```bash
# Check GatewayClass exists
kubectl get gatewayclass

# If not, create one:
kubectl apply -f - <<EOF
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: envoy-gateway
spec:
  controllerName: gateway.envoyproxy.io/gatewayclass-controller
EOF
```

### Issue: HTTPRoute Not Accepted

**Cause**: Missing ReferenceGrant for cross-namespace

**Fix**:
```bash
# Create ReferenceGrant:
kubectl apply -f - <<EOF
apiVersion: gateway.networking.k8s.io/v1
kind: ReferenceGrant
metadata:
  name: allow-app-to-backend
  namespace: backend-ns
spec:
  from:
  - group: gateway.networking.k8s.io
    kind: HTTPRoute
    namespace: app-ns
  to:
  - group: ""
    kind: Service
    name: backend-svc
EOF
```

### Issue: ResolvedRefs=False

**Cause**: Backend service doesn't exist or wrong port

**Fix**:
```bash
# Verify service exists
kubectl get svc backend-svc -n backend-ns

# Check port in HTTPRoute matches service port
kubectl describe svc backend-svc -n backend-ns | grep -E "^Port:|^-"
```

### Issue: TLS Certificate Problems

**Cause**: Secret doesn't exist or wrong namespace

**Fix**:
```bash
# Verify secret exists
kubectl get secret my-tls-cert -n default

# If using cert-manager, check certificate status
kubectl get certificate
kubectl describe certificate my-tls-cert
```

## Validation Script

Use `scripts/validate-migration.sh` to run all checks:

```bash
./scripts/validate-migration.sh

# Expected output:
# - Gateway API CRDs installed: YES
# - GatewayClass accepted: YES
# - Gateway programmed: YES
# - HTTPRoutes accepted: YES/NO
# - ReferenceGrants valid: YES/NO
# - Direct endpoint test: PASS/FAIL
```

---

## Next Steps

- [Controller Comparison](11-CONTROLLER COMPARISON.md)
- [Decommission Ingress NGINX](12-DECOMMISSION-INGRESS.md)
- [Review Precautions](05-PRECAUTIONS.md)
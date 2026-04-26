# Zero-Downtime Migration Strategy

## Overview

This guide provides a step-by-step approach to migrate from Ingress NGINX to Gateway API with zero downtime. The key principle is: **migration fails in the translation layer—before traffic moves—never during cutover.**

## Migration Sequence

```
┌─────────────────────────────────────────────────────────────┐
│  PHASE 1: Preparation (Day 1)                                │
│  - Audit Ingress resources and annotations                  │
│  - Document hostnames, paths, backends                      │
│  - Set DNS TTL to 60 seconds                               │
│  - Backup current configuration                             │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│  PHASE 2: Gateway API Installation (Day 1-2)               │
│  - Verify Kubernetes version >= 1.26                       │
│  - Install Gateway API v1.5.0 CRDs                         │
│  - Deploy Envoy Gateway controller                          │
│  - Verify GatewayClass is Accepted                         │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│  PHASE 3: Resource Conversion (Day 2-7)                     │
│  - Use ingress2gateway to convert Ingress -> HTTPRoutes   │
│  - Review converted resources manually                      │
│  - Create Gateway and ReferenceGrant resources              │
│  - Deploy converted HTTPRoutes                             │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│  PHASE 4: Parallel Testing (Day 7-14)                       │
│  - Run both controllers in parallel                         │
│  - Test Gateway API endpoint directly (bypass DNS)          │
│  - Compare responses with Ingress endpoint                  │
│  - Fix any behavioral differences                           │
│  - Validate under load                                      │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│  PHASE 5: DNS Cutover (Day 14)                              │
│  - Update DNS to point to Gateway API                       │
│  - Monitor for 30 minutes                                    │
│  - Verify error rates < 0.1%                               │
│  - Verify latency baseline maintained                       │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│  PHASE 6: Observation (Day 14-16)                            │
│  - Keep Ingress NGINX running (backup)                      │
│  - Monitor for 24-48 hours                                  │
│  - Address any issues                                       │
│  - Verify clean traffic                                     │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│  PHASE 7: Decommission (Day 16+)                            │
│  - Verify no issues for 24-48 hours                        │
│  - Remove Ingress NGINX deployment                          │
│  - Clean up RBAC and admission webhooks                     │
└─────────────────────────────────────────────────────────────┘
```

---

## Step-by-Step Instructions

### Step 1: Audit Your Ingress Resources

```bash
# Run the audit script
./scripts/audit-ingress.sh

# Or manually
kubectl get ingress -A -o yaml > ingress-backup-$(date +%Y%m%d).yaml

# Count unique annotations
kubectl get ingress -A -o jsonpath='{range .items[*]}{range .metadata.annotations.*}{.key}{"\n"}{end}' | sort -u | head -50

# Identify hostnames
kubectl get ingress -A -o jsonpath='{range .items[*]}{.spec.rules[*].host}{"\n"}' | tr ' ' '\n' | sort -u
```

### Step 2: Set DNS TTL to 60 Seconds

**24-48 hours before DNS cutover**, change your DNS TTL:

```bash
# Check current TTL
dig +short api.example.com

# At your DNS provider (Cloudflare, Route53, etc.):
# Set TTL to 60 seconds for all records you plan to migrate
```

### Step 3: Install Gateway API CRDs

```bash
# Verify Kubernetes version first
kubectl version --short

# If version >= 1.26, install CRDs
./manifests/01-install-gateway-crds.sh

# Verify CRDs installed
kubectl get crd | grep gateway
# Should show: gatewayclasses.gateway.networking.k8s.io
#                       gateways.gateway.networking.k8s.io
#                       httproutes.gateway.networking.k8s.io
#                       referencegrants.gateway.networking.k8s.io
```

### Step 4: Deploy Envoy Gateway

```bash
./manifests/02-deploy-envoy-gateway.sh

# Verify deployment
kubectl get pods -n gateway-system

# Check GatewayClass
kubectl get gatewayclass
# Should show: envoy-gateway, Accepted=true
```

### Step 5: Convert Ingress Resources

```bash
# Install ingress2gateway
go install github.com/kubernetes-sigs/ingress2gateway@v1.0.0

# Convert from file
ingress2gateway print --input-file your-ingress.yaml --providers=ingress-nginx > converted.yaml

# Or convert from cluster
ingress2gateway print --namespace your-namespace --providers=ingress-nginx > converted.yaml

# Review the converted output
# Look for warnings about untranslatable annotations
# Manually verify all resources look correct
```

### Step 6: Create Gateway Resource

```yaml
# gateway.yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: my-gateway
  namespace: gateway-system
spec:
  gatewayClassName: envoy-gateway
  listeners:
  - name: https
    port: 443
    protocol: HTTPS
    hostname: "*.example.com"
    tls:
      certificateRefs:
      - name: example-com-tls
        namespace: default
  - name: http
    port: 80
    protocol: HTTP
    hostname: "*.example.com"
```

```bash
kubectl apply -f gateway.yaml

# Verify Gateway is programmed
kubectl describe gateway my-gateway -n gateway-system
# Look for: "Programmed: True" and "Accepted: True"
```

### Step 7: Create ReferenceGrants (if needed)

For cross-namespace routing:

```yaml
# reference-grant.yaml
apiVersion: gateway.networking.k8s.io/v1
kind: ReferenceGrant
metadata:
  name: allow-app-to-backend
  namespace: backend
spec:
  from:
  - group: gateway.networking.k8s.io
    kind: HTTPRoute
    namespace: app
  to:
  - group: ""
    kind: Service
    name: backend-service
```

```bash
kubectl apply -f reference-grant.yaml
```

### Step 8: Deploy HTTPRoutes

```bash
# Deploy converted HTTPRoutes
kubectl apply -f converted-httproutes.yaml

# Check status
kubectl get httproute -o wide

# Verify Accepted condition
kubectl get httproute -o jsonpath='{range .items[*]}{.metadata.name}: Accepted={.status.conditions[?(@.type=="Accepted")].status}{"\n"}'
```

### Step 9: Test in Parallel

Get Gateway IP and test directly:

```bash
# Get Gateway external IP
GATEWAY_IP=$(kubectl get gateway my-gateway -n gateway-system -o jsonpath='{.status.addresses[0].value}')
echo "Gateway IP: $GATEWAY_IP"

# Get Ingress external IP
INGRESS_IP=$(kubectl get ingress my-app -n default -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
echo "Ingress IP: $INGRESS_IP"

# Test Gateway API directly (bypass DNS)
curl -k https://$GATEWAY_IP -H "Host: app.example.com"

# Compare with Ingress
curl -k https://$INGRESS_IP -H "Host: app.example.com"

# Responses should be identical
```

### Step 10: DNS Cutover

```bash
# At your DNS provider, update A records to point to Gateway IP
# Example for Cloudflare API:
curl -X PUT "https://api.cloudflare.com/client/v4/zones/$ZONE_ID/dns_records/$RECORD_ID" \
  -H "Authorization: Bearer $CF_TOKEN" \
  -H "Content-Type: application/json" \
  --data '{"type":"A","name":"app.example.com","content":"'$GATEWAY_IP'","ttl":60}'

# Verify DNS propagated
dig +short app.example.com

# Should return Gateway IP
```

### Step 11: Monitor Post-Cutover

```bash
# Run validation script
./scripts/validate-migration.sh

# Watch for issues for 30 minutes minimum
watch -n 5 'kubectl get httproute -A'

# Check for errors
kubectl logs -n gateway-system deployment/envoy-gateway --tail=100 | grep -i error
```

### Step 12: Decommission Ingress NGINX

After 24-48 hours of clean operation:

```bash
# Verify no Ingress resources remain
kubectl get ingress -A

# If any remain, migrate or document

# Delete Ingress NGINX Helm release
helm uninstall ingress-nginx -n ingress-nginx

# Or scale to 0 if keeping as backup
kubectl scale deployment ingress-nginx-controller -n ingress-nginx --replicas=0
```

---

## Key Principles

### 1. Migration fails in translation, not cutover
- Spend most time on annotation audit and conversion
- Test thoroughly before touching DNS
- Behavioral equivalence is the goal

### 2. Never migrate in place
- Run both controllers in parallel
- Validate new before cutting old
- Keep rollback option until stable

### 3. One hostname at a time
- Migrate incrementally
- Don't try to migrate everything at once
- Each successful migration builds confidence

### 4. DNS cutover is the last step
- Everything must be validated before DNS change
- DNS is atomic - once changed, traffic flows
- Monitor closely after cutover

---

## Troubleshooting

### HTTPRoute not Accepted

```bash
# Check HTTPRoute conditions
kubectl describe httproute my-route

# Common reasons:
# - Gateway doesn't exist or isn't Accepted
# - Hostname doesn't match Gateway listener
# - Backend service doesn't exist
# - ReferenceGrant missing for cross-namespace
```

### Gateway not Programmed

```bash
# Check Gateway status
kubectl describe gateway my-gateway -n gateway-system

# Verify Envoy Gateway is running
kubectl get pods -n gateway-system

# Check Envoy Gateway logs
kubectl logs -n gateway-system deployment/envoy-gateway --tail=50
```

### Responses differ between Ingress and Gateway

```bash
# Compare headers
curl -sk https://$GATEWAY_IP -H "Host: app.example.com" -I
curl -sk https://$INGRESS_IP -H "Host: app.example.com" -I

# Compare body
curl -sk https://$GATEWAY_IP -H "Host: app.example.com" > gateway-response.txt
curl -sk https://$INGRESS_IP -H "Host: app.example.com" > ingress-response.txt
diff gateway-response.txt ingress-response.txt

# Check for annotations that didn't translate
```

---

## Timeline Summary

| Phase | Duration | Activities |
|-------|----------|------------|
| Preparation | 1-2 days | Audit, backup, DNS TTL |
| Gateway API Installation | 1 day | CRDs, Envoy Gateway |
| Resource Conversion | 3-5 days | ingress2gateway, manual review, ReferenceGrants |
| Parallel Testing | 1-7 days | Validate behavior, fix issues |
| DNS Cutover | 1 day | Update DNS, monitor |
| Observation | 1-2 days | Monitor for issues |
| Decommission | 1 day | Remove Ingress NGINX |

**Total estimated time: 1-2 weeks**

---

## Next Steps

- [Learn about Coexistence](07-COEXISTENCE.md)
- [See ingress2gateway Tool](08-INGRESS2GATEWAY-TOOL.md)
- [Review Traffic Splitting](09-TRAFFIC-SPLITTING.md)
- [Health Verification](10-HEALTH-VERIFICATION.md)
# Precautions and Safety Measures

This document outlines critical safety measures for a safe Ingress NGINX to Gateway API migration.

## Pre-Migration Precautions

### 1. Audit Existing Ingress Resources

Before starting, document all your current Ingress configuration:

```bash
# Get all Ingress resources with annotations
kubectl get ingress -A -o yaml > ingress-backup-$(date +%Y%m%d).yaml

# Count annotations per Ingress
for ns in $(kubectl get ns -o jsonpath='{.items[*].metadata.name}'); do
  echo "=== Namespace: $ns ==="
  kubectl get ingress -n $ns -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{len(.metadata.annotations)}{"\n"}{end}'
done

# List all unique annotations
kubectl get ingress -A -o jsonpath='{range .items[*]}{range .metadata.annotations.*}{.key}{"\n"}{end}' | sort -u
```

### 2. Document Hostnames and Backends

Create a spreadsheet or document tracking:
- Each hostname and its current Ingress IP
- All paths and their backend services
- TLS secrets in use
- Any special annotations

### 3. Identify Untranslatable Configuration

Check for features that cannot be directly migrated:

| Annotation | Action Required |
|------------|-----------------|
| `configuration-snippet` | Redesign routing - no equivalent |
| `server-snippet` | Redesign routing - no equivalent |
| `proxy-body-size` | Use BackendTrafficPolicy (Envoy) |
| `enable-owasp-modsecurity-crs` | Use implementation-specific WAF |
| Global rate limit ConfigMap | Per-route BackendTrafficPolicy |

### 4. Set DNS TTL to 60 Seconds

**24-48 hours before DNS cutover:**

```bash
# Check current TTL
dig +short your-domain.com

# Reduce TTL (do this at your DNS provider)
# Set to 60 seconds for all records you'll be changing
```

### 5. Backup Everything

```bash
# Backup all Ingress resources
kubectl get ingress -A -o yaml > ingress-backup-$(date +%Y%m%d).yaml

# Backup Ingress NGINX Helm values
helm get values ingress-nginx -n ingress-nginx -o yaml > ingress-nginx-values-$(date +%Y%m%d).yaml

# Export all secrets (for TLS certs)
kubectl get secret -A -o yaml > secrets-backup-$(date +%Y%m%d).yaml

# Note: secrets are base64 encoded in the export - ensure backup is secure
```

### 6. Verify Kubernetes Version

Gateway API v1.5.0 requires Kubernetes 1.26+:

```bash
kubectl version --short
# Client: v1.31.0
# Server: v1.30.0  <-- Must be 1.26+

# If server version is below 1.26, you cannot use Gateway API v1.5
# Upgrade Kubernetes first or use an older Gateway API version
```

### 7. Ensure Cluster-Admin Access

CRD installation requires cluster-level permissions:

```bash
kubectl auth can-i create crds --as system:master
# must return "yes"
```

---

## During Migration Precautions

### 1. Never Configure Both for Same Hostname+Path

**CRITICAL**: Do not run both Ingress and HTTPRoute for the same hostname AND path. Controllers will compete for traffic.

**Correct approach**: Migrate one hostname at a time, or use different hostnames.

### 2. Test in Parallel Before DNS Cutover

1. Deploy Gateway API controller (new IP)
2. Convert Ingress to HTTPRoute
3. Test new endpoint directly (bypass DNS)
4. Only cut over DNS after validation passes

```bash
# Get Gateway IP (different from Ingress IP initially)
GATEWAY_IP=$(kubectl get gateway my-gateway -o jsonpath='{.status.addresses[0].value}')

# Test directly
curl -k https://$GATEWAY_IP -H "Host: app.example.com"

# Compare with old endpoint
curl -k https://$OLD_INGRESS_IP -H "Host: app.example.com"
```

### 3. Monitor Error Rates

During validation and cutover:
- HTTP 5xx should be < 0.1%
- Latency should not spike
- TLS handshakes should succeed

```bash
# Monitor for 5xx in real-time
watch 'kubectl get ingress -A | grep -v "No resources"'

# Or use a monitoring tool (Prometheus, Datadog, etc.)
```

### 4. Keep Ingress Running for 24 Hours Post-Cutover

Do NOT uninstall Ingress NGINX immediately. Keep it running for at least 24-48 hours to catch any issues:

```bash
# Keep deployment but scale to 0 if needed
kubectl scale deployment ingress-nginx-controller -n ingress-nginx --replicas=0

# Or keep it running as backup
```

### 5. Have Rollback Ready

```bash
# Rollback script should:
# 1. Revert DNS to original Ingress IP
# 2. Keep Ingress NGINX deployment intact
# 3. Remove HTTPRoutes (but don't delete Gateway resources yet)

./scripts/rollback.sh
```

---

## Rollback Plan

### When to Rollback

- HTTPRoute validation fails repeatedly
- Error rates spike above 1%
- Latency increases by > 50%
- TLS handshake failures occur
- Application functionality breaks

### Rollback Steps

1. **Stop new traffic**: Revert DNS to original Ingress IP
2. **Keep both running**: Gateway API controller stays deployed, HTTPRoutes remain
3. **Investigate**: Review logs, check HTTPRoute status
4. **Fix and retry**: Update HTTPRoutes, validate again

```bash
# Rollback DNS (example for Cloudflare)
# Go to your DNS provider and point records back to Ingress IP

# Verify DNS propagated
dig +short app.example.com

# Check Ingress is receiving traffic
kubectl logs -n ingress-nginx deployment/ingress-nginx-controller --tail=100 | grep app.example.com
```

---

## Security Precautions

### 1. Remove configuration-snippet Before Migration

The `configuration-snippet` annotation was the source of CVE-2025-1974. Remove any usage before migration:

```bash
# Find Ingress resources using configuration-snippet
kubectl get ingress -A -o json | jq -r '.items[] | select(.metadata.annotations."nginx.ingress.kubernetes.io/configuration-snippet" != null) | .metadata.namespace + "/" + .metadata.name'

# Remove the annotation
kubectl edit ingress <name> -n <namespace>
# Delete the nginx.ingress.kubernetes.io/configuration-snippet annotation
```

### 2. Review Cross-Namespace References

Gateway API requires explicit ReferenceGrant for cross-namespace routing:

```yaml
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

### 3. Secure TLS Certificates

- Ensure certificate secrets are accessible to Gateway controller
- Use cert-manager for automated certificate management
- Verify TLS termination works correctly

---

## Validation Checklist

Before DNS cutover, verify:

- [ ] Kubernetes version >= 1.26
- [ ] Gateway API CRDs installed (v1.5.0)
- [ ] Envoy Gateway deployed and running
- [ ] GatewayClass exists and is Accepted
- [ ] Gateway is Programmed
- [ ] HTTPRoute Accepted conditions = True
- [ ] HTTPRoute ResolvedRefs = True
- [ ] All hostnames match between Gateway listener and HTTPRoute
- [ ] ReferenceGrants created for cross-namespace refs
- [ ] Backend services exist and have correct ports
- [ ] TLS certificates exist and are referenced correctly
- [ ] Direct requests to Gateway IP return same responses as Ingress

---

## Post-Migration Precautions

### 1. Monitor for 30 Minutes After Cutover

Watch for:
- HTTP 5xx errors
- TLS handshake failures
- Latency spikes
- DNS propagation issues

### 2. Keep Ingress NGINX for 24-48 Hours

Don't uninstall immediately. Keep the deployment ready as rollback option.

### 3. Verify No Remaining Ingress Resources

```bash
# Check for remaining Ingress resources
kubectl get ingress -A

# If any remain, either migrate them or document why they're still needed
```

### 4. Document Any Issues

Note any problems encountered and how they were resolved for future reference.

---

## Emergency Contacts

Prepare these contacts before migration:
- DNS provider support (for TTL changes)
- Kubernetes cluster support
- Application team contacts
- On-call engineer

---

## Next Steps

- [See Migration Strategy](06-MIGRATION-STRATEGY.md)
- [Learn about Coexistence](07-COEXISTENCE.md)
- [Review Health Verification](10-HEALTH-VERIFICATION.md)
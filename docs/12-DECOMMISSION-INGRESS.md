# Decommissioning Ingress NGINX

## Overview

After successful migration and observation period, Ingress NGINX can be safely decommissioned. This guide provides the step-by-step process.

## When to Decommission

### Timeline Requirements

- DNS cutover completed successfully
- No issues for **24-48 hours** after cutover
- All HTTPRoutes working correctly
- No rollback needed during observation period

### Pre-Decommission Checklist

- [ ] DNS propagated to Gateway API
- [ ] No Ingress resources remain in cluster
- [ ] Traffic flowing correctly through Gateway API
- [ ] Monitoring shows no errors
- [ ] Latency baseline maintained
- [ ] TLS working correctly
- [ ] Rollback plan documented (just in case)

## Decommission Steps

### Step 1: Verify No Ingress Resources Remain

```bash
# Check all namespaces for Ingress resources
kubectl get ingress -A

# If any remain, either:
# 1. Migrate them to HTTPRoute first
# 2. Document why they should remain
# 3. Remove them if obsolete

# Example output when clean:
# No resources found in ingress-nginx namespace.
# No resources found in default namespace.
# (etc.)
```

### Step 2: Check Current Traffic

```bash
# Verify Gateway API is receiving traffic
kubectl logs -n gateway-system deploy/envoy-gateway --tail=100 | grep -E "method=|path=" | head -20

# Check no traffic going to Ingress NGINX
kubectl logs -n ingress-nginx deploy/ingress-nginx-controller --tail=100 | grep -c "app.example.com"
# Should be 0 or very low if traffic migrated
```

### Step 3: Option A - Keep as Backup (Recommended Initially)

If you want to keep the option to rollback quickly:

```bash
# Scale Ingress NGINX to 0 replicas (keep deployment, remove pods)
kubectl scale deployment ingress-nginx-controller -n ingress-nginx --replicas=0

# Or scale to 1 for minimal backup
kubectl scale deployment ingress-nginx-controller -n ingress-nginx --replicas=1

# This keeps everything installed but uses minimal resources
```

### Step 4: Option B - Complete Removal

If you're confident and want clean removal:

```bash
# Delete Helm release
helm list -n ingress-nginx
# NAME                NAMESPACE       REVISION UPDATED         STATUS
# ingress-nginx       ingress-nginx   1        2026-04-01   deployed

helm uninstall ingress-nginx -n ingress-nginx

# Verify removal
helm list -n ingress-nginx
# (empty)
```

### Step 5: Remove RBAC Resources

```bash
# Check RBAC resources
kubectl get clusterrole | grep ingress
kubectl get clusterrolebinding | grep ingress
kubectl get role,rolebinding -n ingress-nginx

# Remove cluster RBAC
kubectl delete clusterrole ingress-nginx-controller
kubectl delete clusterrolebinding ingress-nginx-controller

# Remove namespace RBAC (if any remain)
kubectl delete role -n ingress-nginx ingress-nginx-controller
kubectl delete rolebinding -n ingress-nginx ingress-nginx-controller
```

### Step 6: Remove Admission Webhooks

```bash
# Check for webhook configurations
kubectl get validatingwebhookconfiguration | grep ingress
kubectl get mutatingwebhookconfiguration | grep ingress

# Remove if exist
kubectl delete validatingwebhookconfiguration ingress-nginx-admission
kubectl delete mutatingwebhookconfiguration ingress-nginx-admission
```

### Step 7: Clean Up ConfigMaps and Secrets

```bash
# List ConfigMaps in ingress-nginx namespace
kubectl get configmap -n ingress-nginx

# List Secrets in ingress-nginx namespace
kubectl get secret -n ingress-nginx

# Remove configmaps (check they're not used elsewhere first)
kubectl delete configmap <configmap-name> -n ingress-nginx

# Secrets should generally be kept (TLS certs might be needed)
# Only delete if you're sure they're not needed
```

### Step 8: Remove Namespace (Optional)

```bash
# Only if namespace is empty and you're sure
kubectl get all -n ingress-nginx

# If only namespace remains:
kubectl delete namespace ingress-nginx

# Warning: This is irreversible. Ensure all resources removed first.
```

### Step 9: Verify Clean Cluster

```bash
# Verify no Ingress NGINX resources remain
kubectl get all -A | grep -i ingress
# Should return nothing related to ingress-nginx

# Verify Gateway API is working
kubectl get gateway -A
kubectl get httproute -A

# Check for any remaining nginx references
kubectl get all -A -o yaml | grep -i "ingress-nginx" | grep -v "namespace"
# Should return empty
```

## Complete Decommission Command Reference

```bash
#!/bin/bash
# complete-decommission.sh

set -e

echo "=== Ingress NGINX Complete Decommission ==="

# 1. Verify no Ingress resources
echo "Checking for remaining Ingress resources..."
remaining=$(kubectl get ingress -A --no-headers 2>/dev/null | wc -l)
if [ $remaining -gt 0 ]; then
  echo "ERROR: $remaining Ingress resources still exist. Migrate or remove first."
  exit 1
fi
echo "No Ingress resources remain."

# 2. Scale to 0
echo "Scaling Ingress NGINX controller to 0..."
kubectl scale deployment ingress-nginx-controller -n ingress-nginx --replicas=0 2>/dev/null || true

# 3. Uninstall Helm
echo "Removing Helm release..."
helm uninstall ingress-nginx -n ingress-nginx 2>/dev/null || true

# 4. Remove RBAC
echo "Removing RBAC resources..."
kubectl delete clusterrole ingress-nginx-controller 2>/dev/null || true
kubectl delete clusterrolebinding ingress-nginx-controller 2>/dev/null || true

# 5. Remove webhooks
echo "Removing webhook configurations..."
kubectl delete validatingwebhookconfiguration ingress-nginx-admission 2>/dev/null || true
kubectl delete mutatingwebhookconfiguration ingress-nginx-admission 2>/dev/null || true

# 6. Delete namespace (optional - uncomment if sure)
# echo "Deleting namespace..."
# kubectl delete namespace ingress-nginx

echo "=== Decommission Complete ==="
echo "Gateway API is now handling all traffic."
echo "Keep HTTPRoutes and Gateway resources for future management."
```

## What NOT to Remove

### Keep These Resources

| Resource | Reason |
|----------|--------|
| TLS Secrets | May be needed by other services |
| cert-manager Certificates | Managed separately |
| Services in other namespaces | Not part of Ingress NGINX |
| Application deployments | Not related to ingress |

### Verify Before Removing

```bash
# Check what else might be using ingress-nginx namespace
kubectl get all -n ingress-nginx

# Check if any secrets are referenced elsewhere
kubectl get secret -n ingress-nginx -o yaml | grep -E "name:|namespace:"
```

## Post-Decommission Verification

### Confirm Traffic Flow

```bash
# Test Gateway API is handling traffic
GATEWAY_IP=$(kubectl get gateway my-gateway -n gateway-system -o jsonpath='{.status.addresses[0].value}')
curl -sk -H "Host: app.example.com" https://$GATEWAY_IP/health

# Check for any 5xx errors
kubectl logs -n gateway-system deploy/envoy-gateway --since=1h | grep -E "5[0-9][0-9]"
# Should be empty or minimal
```

### Document the Migration

Create a migration summary document:

```markdown
# Ingress NGINX to Gateway API Migration Summary

## Migration Date
<date>

## Ingress Resources Migrated
- <list of migrated hostnames>

## Gateway API Resources Created
- Gateway: <name>
- HTTPRoutes: <list>
- ReferenceGrants: <list>

## Issues Encountered
- <any issues and resolutions>

## Post-Migration Notes
- <any important notes>
```

## Rollback (Emergency)

If critical issues arise after decommission:

```bash
# Emergency: Redeploy Ingress NGINX
# This is a last resort - only if Gateway API has critical issues

# 1. Reinstall via Helm
helm install ingress-nginx ingress-nginx/ingress-nginx \
  -n ingress-nginx \
  --create-namespace \
  -f ingress-nginx-values-backup.yaml

# 2. Point DNS back to Ingress
# At your DNS provider, update records to Ingress IP

# 3. Investigate Gateway API issues
```

**Note**: Rollback after decommission is complex. It's better to keep Gateway API working or fix issues rather than rollback.

---

## Summary Checklist

- [ ] No Ingress resources remain
- [ ] Helm release removed
- [ ] RBAC resources removed
- [ ] Webhook configurations removed
- [ ] ConfigMaps removed
- [ ] Namespace cleaned or removed
- [ ] Traffic flowing through Gateway API
- [ ] Monitoring shows healthy state
- [ ] Migration documented

---

## Next Steps

Once decommission is complete:

1. **Update documentation** with new architecture
2. **Monitor** for first week post-decommission
3. **Clean up** any old backups
4. **Update** CI/CD pipelines if applicable
5. **Train team** on Gateway API management

---

For any issues during decommission, refer to:
- [Health Verification](10-HEALTH-VERIFICATION.md)
- [Precautions](05-PRECAUTIONS.md)
- [Migration Strategy](06-MIGRATION-STRATEGY.md)
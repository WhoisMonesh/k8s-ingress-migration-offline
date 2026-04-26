#!/bin/bash
# audit-ingress.sh - Audit all Ingress resources for annotations

set -e

echo "=== Ingress NGINX Annotation Audit ==="
echo ""

# Check for Ingress resources
TOTAL=$(kubectl get ingress -A --no-headers 2>/dev/null | wc -l)
if [ "$TOTAL" -eq 0 ]; then
  echo "No Ingress resources found in any namespace."
  exit 0
fi

echo "Found $TOTAL Ingress resource(s)"
echo ""

# Get all unique annotations
echo "=== Unique Annotations in Use ==="
ANNOTATIONS=$(kubectl get ingress -A -o jsonpath='{range .items[*]}{range .metadata.annotations.*}{.key}{"\n"}{end}' 2>/dev/null | sort -u)

if [ -z "$ANNOTATIONS" ]; then
  echo "No annotations found"
else
  echo "$ANNOTATIONS"
  echo ""
  echo "Total unique annotations: $(echo "$ANNOTATIONS" | wc -l)"
fi

echo ""
echo "=== Ingress NGINX Specific Annotations ==="
kubectl get ingress -A -o json | jq -r '
.items[] |
select(.metadata.annotations | length > 0) |
"\(.metadata.namespace)/\(.metadata.name):" +
(pairs | to_entries[] | " \(.key)")
' 2>/dev/null | grep "nginx.ingress.kubernetes.io" | head -50

echo ""
echo "=== Ingress by Namespace ==="
kubectl get ingress -A -o wide

echo ""
echo "=== Hostnames Summary ==="
kubectl get ingress -A -o jsonpath='{range .items[*]}{.spec.rules[*].host}{"\n"}{end}' 2>/dev/null | tr ' ' '\n' | sort -u | grep -v "^$"

echo ""
echo "=== TLS Configuration ==="
kubectl get ingress -A -o json | jq -r '
.items[] |
select(.spec.tls != null and .spec.tls | length > 0) |
"\(.metadata.namespace)/\(.metadata.name): tls hosts = \(.spec.tls[].hosts)"
' 2>/dev/null

echo ""
echo "=== Annotation Count by Ingress ==="
kubectl get ingress -A -o jsonpath='{range .items[*]}{.metadata.namespace}/{.metadata.name}: \(len(.metadata.annotations)) annotations{"\n"}{end}'

echo ""
echo "=== Untranslatable Annotations (configuration-snippet, server-snippet) ==="
kubectl get ingress -A -o json | jq -r '
.items[] |
select(.metadata.annotations."nginx.ingress.kubernetes.io/configuration-snippet" != null) |
"\(.metadata.namespace)/\(.metadata.name): USES configuration-snippet (NO GATEWAY API EQUIVALENT)"
' 2>/dev/null

kubectl get ingress -A -o json | jq -r '
.items[] |
select(.metadata.annotations."nginx.ingress.kubernetes.io/server-snippet" != null) |
"\(.metadata.namespace)/\(.metadata.name): USES server-snippet (NO GATEWAY API EQUIVALENT)"
' 2>/dev/null

echo ""
echo "=== Ingress NGINX Class Usage ==="
kubectl get ingress -A -o jsonpath='{range .items[*]}{.metadata.namespace}/{.metadata.name}: ingressClassName=.spec.ingressClassName{"\n"}{end}'

echo ""
echo "=== Migration Action Items ==="
echo "1. Review the above annotations and identify which need manual redesign"
echo "2. configuration-snippet and server-snippet have NO Gateway API equivalent"
echo "3. Rate limiting, auth, and custom config require implementation-specific solutions"
echo "4. Use ingress2gateway tool to convert remaining configuration"
echo ""

# Export full Ingress YAML for backup
BACKUP_FILE="ingress-backup-$(date +%Y%m%d-%H%M%S).yaml"
kubectl get ingress -A -o yaml > "$BACKUP_FILE"
echo "Full Ingress backup saved to: $BACKUP_FILE"
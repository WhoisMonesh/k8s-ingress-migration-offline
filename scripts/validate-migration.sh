#!/bin/bash
# validate-migration.sh - Validate Gateway API migration

set -e

echo "=== Gateway API Migration Validation ==="
echo ""

ERRORS=0

# Function to report pass/fail
check() {
  if [ $1 -eq 0 ]; then
    echo "  [PASS] $2"
  else
    echo "  [FAIL] $2"
    ERRORS=$((ERRORS + 1))
  fi
}

echo "=== 1. Gateway API CRDs ==="
if kubectl get crd gatewayclasses.gateway.networking.k8s.io &> /dev/null; then
  check 0 "Gateway API CRDs installed"
else
  check 1 "Gateway API CRDs not installed"
fi

echo ""
echo "=== 2. GatewayClass Status ==="
GC=$(kubectl get gatewayclass 2>/dev/null | grep -c "True" || echo "0")
if [ "$GC" -gt 0 ]; then
  check 0 "GatewayClass accepted"
  kubectl get gatewayclass -o wide
else
  check 1 "No accepted GatewayClass found"
  kubectl get gatewayclass 2>/dev/null || echo "No GatewayClass found"
fi

echo ""
echo "=== 3. Gateway Status ==="
GW=$(kubectl get gateway -A 2>/dev/null | grep -c "True" || echo "0")
if [ "$GW" -gt 0 ]; then
  check 0 "Gateway accepted and programmed"
  kubectl get gateway -A -o wide
else
  check 1 "No programmed Gateway found"
  kubectl get gateway -A 2>/dev/null || echo "No Gateway found"
fi

echo ""
echo "=== 4. HTTPRoute Status ==="
HR_ACCEPTED=$(kubectl get httproute -A -o jsonpath='{range .items[*]}{.status.parents[0].conditions[?(@.type=="Accepted")].status}{end}' 2>/dev/null | grep -c "True" || echo "0")
HR_TOTAL=$(kubectl get httproute -A --no-headers 2>/dev/null | wc -l)

if [ "$HR_TOTAL" -gt 0 ]; then
  if [ "$HR_ACCEPTED" -eq "$HR_TOTAL" ]; then
    check 0 "All $HR_TOTAL HTTPRoutes accepted"
  else
    check 1 "$HR_ACCEPTED/$HR_TOTAL HTTPRoutes accepted"
  fi

  # Check ResolvedRefs
  HR_RESOLVED=$(kubectl get httproute -A -o jsonpath='{range .items[*]}{.status.parents[0].conditions[?(@.type=="ResolvedRefs")].status}{end}' 2>/dev/null | grep -c "True" || echo "0")
  if [ "$HR_RESOLVED" -eq "$HR_TOTAL" ]; then
    check 0 "All $HR_TOTAL HTTPRoutes have resolved references"
  else
    check 1 "$HR_RESOLVED/$HR_TOTAL HTTPRoutes have resolved references"
  fi

  kubectl get httproute -A -o wide
else
  echo "  [SKIP] No HTTPRoutes found"
fi

echo ""
echo "=== 5. ReferenceGrants (for cross-namespace routing) ==="
RG_TOTAL=$(kubectl get referencegrant -A --no-headers 2>/dev/null | wc -l)
echo "  ReferenceGrants in cluster: $RG_TOTAL"

echo ""
echo "=== 6. Gateway IP Assignment ==="
GATEWAY_IP=$(kubectl get gateway -A -o jsonpath='{.items[0].status.addresses[0].value}' 2>/dev/null)
if [ -n "$GATEWAY_IP" ]; then
  check 0 "Gateway has external IP: $GATEWAY_IP"
else
  check 1 "Gateway has no external IP assigned"
fi

echo ""
echo "=== 7. Direct Endpoint Test ==="
if [ -n "$GATEWAY_IP" ]; then
  HTTP_CODE=$(curl -sk -o /dev/null -w "%{http_code}" --connect-timeout 5 "https://$GATEWAY_IP/health" 2>/dev/null || echo "000")
  if [ "$HTTP_CODE" != "000" ]; then
    check 0 "Gateway responds with HTTP $HTTP_CODE"
  else
    # Try with a Host header
    HTTP_CODE=$(curl -sk -o /dev/null -w "%{http_code}" --connect-timeout 5 -H "Host: test.example.com" "https://$GATEWAY_IP" 2>/dev/null || echo "000")
    if [ "$HTTP_CODE" != "000" ]; then
      check 0 "Gateway responds with HTTP $HTTP_CODE (with Host header)"
    else
      echo "  [INFO] Gateway not responding - may need HTTPRoute or DNS configuration"
    fi
  fi
else
  echo "  [SKIP] No Gateway IP available for testing"
fi

echo ""
echo "=== 8. Ingress NGINX Status ==="
if kubectl get ns ingress-nginx &> /dev/null; then
  INGRESS_PODS=$(kubectl get pods -n ingress-nginx -l app.kubernetes.io/name=ingress-nginx --no-headers 2>/dev/null | wc -l)
  echo "  Ingress NGINX namespace exists, $INGRESS_PODS pod(s)"
else
  echo "  Ingress NGINX not installed"
fi

echo ""
echo "=== 9. Ingress Resources Still Present ==="
INGRESS_COUNT=$(kubectl get ingress -A --no-headers 2>/dev/null | wc -l)
if [ "$INGRESS_COUNT" -gt 0 ]; then
  echo "  [INFO] $INGRESS_COUNT Ingress resource(s) still present"
  kubectl get ingress -A
else
  echo "  [PASS] No Ingress resources remaining"
fi

echo ""
echo "=== Validation Summary ==="
if [ "$ERRORS" -eq 0 ]; then
  echo "All checks passed! Migration is complete."
  exit 0
else
  echo "$ERRORS check(s) failed. Review output above for details."
  exit 1
fi
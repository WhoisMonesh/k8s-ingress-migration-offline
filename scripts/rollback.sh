#!/bin/bash
# rollback.sh - Rollback from Gateway API to Ingress NGINX

set -e

echo "=== Gateway API to Ingress NGINX Rollback ==="
echo ""

# Confirmation prompt
read -p "This will point DNS back to Ingress NGINX. Continue? (y/N) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
  echo "Rollback cancelled."
  exit 0
fi

# Check prerequisites
if ! kubectl get ns ingress-nginx &> /dev/null; then
  echo "ERROR: Ingress NGINX namespace not found."
  echo "Cannot rollback - Ingress NGINX may have been removed."
  exit 1
fi

INGRESS_IP=$(kubectl get svc -n ingress-nginx ingress-nginx-controller -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null)
if [ -z "$INGRESS_IP" ]; then
  echo "ERROR: Could not get Ingress NGINX external IP."
  exit 1
fi

echo "Ingress NGINX external IP: $INGRESS_IP"
echo ""

echo "=== Rollback Steps ==="
echo "1. Revert DNS to point to Ingress NGINX IP: $INGRESS_IP"
echo "2. HTTPRoutes will remain deployed but traffic will go to Ingress NGINX"
echo "3. Monitor Ingress NGINX logs to confirm traffic is received"
echo ""

# Ask for DNS zone info
read -p "Enter the domain to rollback (e.g., app.example.com): " DOMAIN
if [ -z "$DOMAIN" ]; then
  echo "ERROR: Domain required"
  exit 1
fi

echo ""
echo "=== Manual DNS Rollback Required ==="
echo "Please go to your DNS provider and:"
echo "1. Set A record for $DOMAIN to $INGRESS_IP"
echo "2. Set TTL to 300 (5 minutes)"
echo ""
read -p "Press Enter when DNS has been updated..."

# Verify DNS
echo ""
echo "Verifying DNS propagation..."
sleep 5
CURRENT_IP=$(dig +short "$DOMAIN" 2>/dev/null | head -1)

if [ "$CURRENT_IP" == "$INGRESS_IP" ]; then
  echo "  [OK] DNS now points to Ingress NGINX"
elif [ -n "$CURRENT_IP" ]; then
  echo "  [WARNING] DNS may not have propagated yet. Current IP: $CURRENT_IP"
  echo "           Expected: $INGRESS_IP"
else
  echo "  [WARNING] Could not verify DNS. Please check manually."
fi

echo ""
echo "=== Monitoring ==="
echo "Watch Ingress NGINX logs for traffic:"
echo "  kubectl logs -n ingress-nginx deployment/ingress-nginx-controller --tail=100 -f"
echo ""
echo "Watch for requests to $DOMAIN"
echo ""

echo "=== Post-Rollback Checklist ==="
echo "- [ ] DNS propagated to $INGRESS_IP"
echo "- [ ] Ingress NGINX receiving traffic"
echo "- [ ] No 5xx errors on Ingress NGINX"
echo "- [ ] Application functioning normally"
echo ""
echo "Gateway API resources (HTTPRoutes, Gateway) remain deployed."
echo "They will not receive traffic while Ingress NGINX is active."
echo ""
echo "To re-migrate later:"
echo "1. Update DNS to point to Gateway API IP"
echo "2. Use: kubectl apply -f converted-httproute.yaml"
echo ""

echo "=== Rollback Complete ==="
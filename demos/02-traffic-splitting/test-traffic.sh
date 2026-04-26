#!/bin/bash
# test-traffic.sh - Test traffic distribution between backends

GATEWAY_IP=$1
ITERATIONS=${2:-100}
HOST=${3:-my-app.example.com}

if [ -z "$GATEWAY_IP" ]; then
  echo "Usage: $0 <gateway-ip> [iterations] [hostname]"
  echo "Example: $0 10.0.0.100 100 my-app.example.com"
  exit 1
fi

echo "Sending $ITERATIONS requests to $GATEWAY_IP (Host: $HOST)"
echo ""

v1_count=0
v2_count=0
errors=0

for i in $(seq 1 $ITERATIONS); do
  response=$(curl -sk -o /dev/null -w "%{http_code}" \
    -H "Host: $HOST" \
    --connect-timeout 3 \
    "https://$GATEWAY_IP/" 2>/dev/null)

  if [ "$response" = "200" ]; then
    # Get version indicator from response headers or body
    version=$(curl -sk -H "Host: $HOST" "https://$GATEWAY_IP/" 2>/dev/null | grep -o '"version":"[^"]*"' | head -1)

    if [[ "$version" == *"v2"* ]]; then
      ((v2_count++))
    else
      ((v1_count++))
    fi
  else
    ((errors++))
  fi
done

echo "=== Traffic Distribution ==="
echo "v1 (stable): $v1_count ($(echo "scale=1; $v1_count * 100 / $ITERATIONS" | bc)%)"
echo "v2 (canary): $v2_count ($(echo "scale=1; $v2_count * 100 / $ITERATIONS" | bc)%)"
echo "errors:      $errors"
echo ""

# Calculate expected vs actual
expected_canary=10
actual_canary=$(echo "scale=1; $v2_count * 100 / $ITERATIONS" | bc)
difference=$(echo "scale=1; $actual_canary - $expected_canary" | bc | tr -d '-')

if [ $(echo "$difference > 15" | bc) -eq 1 ]; then
  echo "WARNING: Actual distribution differs from expected by more than 15%"
  echo "Expected ~10% canary, got $actual_canary%"
else
  echo "Traffic distribution within expected range"
fi
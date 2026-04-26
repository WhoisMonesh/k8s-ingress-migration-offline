#!/bin/bash
# convert-with-ingress2gateway.sh - Convert Ingress to Gateway API using ingress2gateway

set -e

INPUT_FILE="${1:-}"
NAMESPACE="${2:-}"

echo "=== Converting Ingress to Gateway API ==="
echo ""

# Check if ingress2gateway is installed
if ! command -v ingress2gateway &> /dev/null; then
  echo "ingress2gateway not found."
  echo "Installing..."
  go install github.com/kubernetes-sigs/ingress2gateway@v1.0.0

  if ! command -v ingress2gateway &> /dev/null; then
    echo "ERROR: Failed to install ingress2gateway"
    echo "  Install manually: go install github.com/kubernetes-sigs/ingress2gateway@v1.0.0"
    exit 1
  fi
  echo "ingress2gateway installed successfully"
fi

echo "ingress2gateway version:"
ingress2gateway version
echo ""

# Determine conversion method
if [ -n "$INPUT_FILE" ]; then
  # Convert from file
  echo "Converting from file: $INPUT_FILE"
  OUTPUT_FILE="${3:-converted-from-file.yaml}"

  echo "Running: ingress2gateway print --input-file $INPUT_FILE --providers=ingress-nginx"
  ingress2gateway print --input-file "$INPUT_FILE" --providers=ingress-nginx > "$OUTPUT_FILE"

elif [ -n "$NAMESPACE" ]; then
  # Convert from cluster namespace
  echo "Converting from cluster namespace: $NAMESPACE"
  OUTPUT_FILE="${3:-converted-from-cluster-$NAMESPACE.yaml}"

  ingress2gateway print --namespace "$NAMESPACE" --providers=ingress-nginx > "$OUTPUT_FILE"

else
  # Convert from entire cluster
  echo "Converting from entire cluster (all namespaces)"
  OUTPUT_FILE="${3:-converted-from-cluster.yaml}"

  ingress2gateway print --providers=ingress-nginx > "$OUTPUT_FILE"
fi

echo ""
echo "Conversion complete. Output: $OUTPUT_FILE"
echo ""

# Show summary
echo "=== Conversion Summary ==="
echo "Gateway resources:"
grep -c "^kind: Gateway" "$OUTPUT_FILE" || echo "0"

echo "HTTPRoute resources:"
grep -c "^kind: HTTPRoute" "$OUTPUT_FILE" || echo "0"

echo "ReferenceGrant resources:"
grep -c "^kind: ReferenceGrant" "$OUTPUT_FILE" || echo "0"

echo ""
echo "=== Warnings (review carefully) ==="
grep -A2 "WARNING:" "$OUTPUT_FILE" || echo "No warnings"

echo ""
echo "=== Next Steps ==="
echo "1. Review the converted file: less $OUTPUT_FILE"
echo "2. Check for any warnings about untranslatable annotations"
echo "3. Manually verify all resources are correct"
echo "4. Apply with: kubectl apply -f $OUTPUT_FILE --dry-run=server"
echo "5. If dry-run passes, apply: kubectl apply -f $OUTPUT_FILE"
echo ""

# Show file content summary
echo "=== Output Preview ==="
head -100 "$OUTPUT_FILE"
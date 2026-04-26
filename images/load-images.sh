#!/bin/bash
# load-images.sh - Load container images from tar files (air-gapped environment)

set -e

echo "=== Loading Container Images from Tar Files ==="
echo ""

SAVED_DIR="saved"

if [ ! -d "$SAVED_DIR" ]; then
    echo "ERROR: 'saved' directory not found."
    echo "Ensure tar files are in ./saved/ directory."
    exit 1
fi

LOADED=0
FAILED=0

for tar_file in "$SAVED_DIR"/*.tar; do
    if [ -f "$tar_file" ]; then
        echo "Loading: $tar_file"
        if docker load -i "$tar_file"; then
            echo "  OK Loaded: $tar_file"
            LOADED=$((LOADED + 1))
        else
            echo "ERROR: Failed to load $tar_file"
            FAILED=$((FAILED + 1))
        fi
        echo ""
    fi
done

echo "=== Loading Summary ==="
echo "Loaded: $LOADED image(s)"
if [ $FAILED -gt 0 ]; then
    echo "Failed: $FAILED"
fi

echo ""
echo "Loaded images:"
docker images | grep -E "envoy-gateway|redis|nginx-gateway|prometheus|grafana" || true

echo ""
echo "Next steps:"
echo "  1. Tag images for your private registry (if needed)"
echo "  2. Update image references in manifests if using private registry"
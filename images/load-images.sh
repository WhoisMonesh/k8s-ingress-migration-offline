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

# Load all tar files
for tar_file in "$SAVED_DIR"/*.tar; do
    if [ -f "$tar_file" ]; then
        echo "Loading: $tar_file"
        docker load -i "$tar_file"
        echo "  ✓ Loaded: $tar_file"
        echo ""
    fi
done

echo "=== All images loaded successfully ==="
echo ""
echo "Loaded images:"
docker images | grep -E "envoy-gateway|redis|nginx-gateway"
echo ""
echo "Next steps:"
echo "  1. Tag images for your private registry (if needed)"
echo "  2. Push to private registry with ./push-to-private-registry.sh"
echo "  3. Update image references in manifests"
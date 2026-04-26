#!/bin/bash
# save-images.sh - Save pulled images to tar files for offline transfer

set -e

echo "=== Saving Container Images to Tar Files ==="
echo ""

mkdir -p saved

IMAGES=(
    "envoy-gateway/envoy-gateway:v1.8.0-rc.0"
    "redis:7.2-alpine"
    "nginx/nginx-gateway-fabric:1.4.0"
    "prom/prometheus:v2.45.0"
    "grafana/grafana:10.0.0"
)

for image in "${IMAGES[@]}"; do
    # Create safe filename
    safe_name=$(echo "$image" | tr ':/' '-')
    tar_file="saved/${safe_name}.tar"

    echo "Saving: $image -> $tar_file"
    docker save -o "$tar_file" "$image"
    echo "  ✓ Saved: $tar_file"
    echo ""
done

echo "=== All images saved successfully ==="
echo ""
echo "Image tar files are in: ./saved/"
ls -la saved/
echo ""
echo "Next steps:"
echo "  1. Transfer 'saved' folder to air-gapped environment"
echo "  2. Use ./load-images.sh in the air-gapped environment"
#!/bin/bash
# pull-images.sh - Pull required container images for offline use

set -e

echo "=== Pulling Container Images for Offline Migration ==="
echo ""

IMAGES=(
    "envoy-gateway/envoy-gateway:v1.8.0-rc.0"
    "redis:7.2-alpine"
    "nginx/nginx-gateway-fabric:1.4.0"
    "prom/prometheus:v2.45.0"
    "grafana/grafana:10.0.0"
)

for image in "${IMAGES[@]}"; do
    echo "Pulling: $image"
    docker pull "$image"
    echo "  ✓ Pulled: $image"
    echo ""
done

echo "=== All images pulled successfully ==="
echo ""
echo "Next step: ./save-images.sh to save images to tar files"
echo ""
# Offline/Air-Gapped Migration Guide

This document provides specific guidance for migrating Ingress NGINX to Gateway API in fully offline or air-gapped environments.

## Overview

In air-gapped environments, you cannot access external registries or download files during migration. This guide ensures you have everything needed before starting migration.

## Pre-Migration Checklist (Online Machine)

Before going offline, prepare the following:

### 1. Container Images

```bash
# Pull required images
docker pull envoy-gateway/envoy-gateway:v1.8.0-rc.0
docker pull redis:7.2-alpine

# Save to tar
docker save -o images/envoy-gateway.tar envoy-gateway/envoy-gateway:v1.8.0-rc.0
docker save -o images/redis.tar redis:7.2-alpine

# Or use the provided script
cd images
./pull-images.sh
./save-images.sh
```

### 2. Gateway API CRDs

The CRDs are included in `gateway-api-crds/standard-install.yaml`. No download needed.

### 3. ingress2gateway Tool

Pre-compiled binaries are in `ingress2gateway/`:
- `ingress2gateway-linux-amd64` - Linux x86_64
- `ingress2gateway-windows-amd64.exe` - Windows x86_64

### 4. Envoy Gateway Installation

Use manifests in `envoy-gateway/`:
- `envoy-gateway.yaml` - Standard installation
- `values.yaml` - Helm values for air-gapped registry

## Transfer to Air-Gapped Environment

Transfer the entire repository via:
- USB drive
- Internal artifact registry
- Mounted network storage

## Air-Gapped Installation Steps

### Step 1: Load Container Images

```bash
cd images

# Load from tar files
./load-images.sh

# Or manually:
docker load -i envoy-gateway.tar
docker load -i redis.tar

# Tag for your private registry
docker tag envoy-gateway/envoy-gateway:v1.8.0-rc.0 your-private-registry/envoy-gateway:v1.8.0-rc.0
docker push your-private-registry/envoy-gateway:v1.8.0-rc.0
```

### Step 2: Install Gateway API CRDs

```bash
cd manifests

# CRDs are local - no download needed
./01-install-gateway-crds.sh

# Verify
kubectl get crd gatewayclasses.gateway.networking.k8s.io
```

### Step 3: Deploy Envoy Gateway (Offline)

Update image references in `envoy-gateway/envoy-gateway.yaml`:

```yaml
# Before (original)
image: envoy-gateway/envoy-gateway:v1.8.0-rc.0

# After (private registry)
image: your-private-registry/envoy-gateway:v1.8.0-rc.0
```

Then deploy:

```bash
cd manifests
./02-deploy-envoy-gateway.sh
```

### Step 4: Audit Ingress Resources

```bash
./scripts/audit-ingress.sh
```

### Step 5: Convert Ingress to HTTPRoute

```bash
cd ingress2gateway

# Make tool executable (Linux)
chmod +x ingress2gateway-linux-amd64

# Convert Ingress file
./ingress2gateway-linux-amd64 print --input-file /path/to/ingress.yaml --providers=ingress-nginx > converted.yaml
```

### Step 6: Validate Migration

```bash
./scripts/validate-migration.sh
```

## Offline Migration Script

A complete offline migration script is provided:

```bash
./scripts/offline-migration.sh
```

This script runs all steps in sequence with validation checkpoints.

## Setting Up Private Registry

If you have a private registry, use the `images/` scripts:

```bash
# On online machine - save images
cd images
./pull-images.sh
./save-images.sh

# Transfer to air-gapped environment

# On air-gapped machine - load and push
cd images
./load-images.sh
./push-to-private-registry.sh your-registry.example.com
```

## Handling Updates in Air-Gapped Environments

### Security Updates

Without internet, you cannot pull live updates. To stay secure:

1. **Subscribe to security bulletins** - Get notified of CVEs
2. **Download updates periodically** - When you have connectivity
3. **Plan for upgrades** - Schedule connectivity windows for updates

### Version Upgrades

To upgrade Envoy Gateway in air-gapped:

1. Download new version on online machine
2. Save images and manifests
3. Transfer to air-gapped environment
4. Apply updates during maintenance window

## Troubleshooting

### Images Won't Load

```bash
# Check if images exist
docker images | grep envoy

# Load explicitly
docker load < envoy-gateway.tar
```

### CRD Installation Fails

```bash
# Check file exists
ls -la gateway-api-crds/standard-install.yaml

# Apply directly
kubectl apply -f gateway-api-crds/standard-install.yaml
```

### Envoy Gateway Won't Start

```bash
# Check image pull errors
kubectl describe pod -n gateway-system

# If image pull error, update image reference:
kubectl edit deployment -n gateway-system envoy-gateway

# Update the image field to your private registry
```

### ingress2gateway Fails

```bash
# Check file permissions
chmod +x ingress2gateway-linux-amd64

# Run directly
./ingress2gateway-linux-amd64 --help
```

## Network Isolation Requirements

For complete isolation, ensure:

- No egress internet access from Kubernetes nodes
- Private registry accessible internally
- No DNS resolution to external domains
- Firewall blocks all outbound traffic

## Best Practices

1. **Double-check manifests** - No external dependencies
2. **Test in staging first** - Validate before production
3. **Keep backups** - Original Ingress YAMLs
4. **Document changes** - Track modifications
5. **Plan rollback** - Know how to revert

## Offline Migration Timeline

| Phase | Time | Action |
|-------|------|--------|
| **Prep** | 1-2 days | Prepare offline package |
| **Transfer** | Variable | Move files to air-gapped |
| **Install CRDs** | 30 min | Gateway API setup |
| **Deploy Gateway** | 1 hour | Envoy Gateway installation |
| **Convert Resources** | 1-4 hours | Ingress to HTTPRoute |
| **Validate** | 2-4 hours | Test all routes |
| **Cutover** | 1-2 hours | DNS switch |
| **Observe** | 24-48 hours | Monitor behavior |

## Emergency Procedures

### Network Access Lost During Migration

1. Stop migration process
2. Keep Ingress NGINX running (it still works)
3. Complete migration when connectivity restored
4. Never leave systems in half-migrated state

### Image Load Failure

1. Verify tar file integrity
2. Check disk space
3. Try loading individual images
4. Use alternative loading methods (containerd/crictl)

## Security Considerations

- **Verify all images** before loading
- **Use image signing** if available
- **Scan for vulnerabilities** on online machine before transfer
- **Restrict registry access** to authorized personnel
- **Monitor for anomalies** during migration

## Documentation

See also:
- [Migration Strategy](06-MIGRATION-STRATEGY.md)
- [Gateway API Introduction](02-GATEWAY-API-INTRODUCTION.md)
- [Controller Comparison](11-CONTROLLER-COMPARISON.md)
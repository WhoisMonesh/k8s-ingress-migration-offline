# CLAUDE.md - Offline Ingress Migration Guide

This repository is designed for migrating from Ingress NGINX to Kubernetes Gateway API in fully offline/air-gapped environments.

## Purpose

This project provides a complete, self-contained migration toolkit for organizations with:
- No internet connectivity
- Private cloud environments
- Banks and financial institutions
- Government agencies
- Any air-gapped Kubernetes cluster

## Key Principle

**Zero network dependency** - Everything needed for migration is included in this repository.

## Repository Structure

- `gateway-api-crds/` - Gateway API v1.5.0 CRD manifests (no download needed)
- `envoy-gateway/` - Envoy Gateway installation files for offline use
- `images/` - Scripts and lists for air-gapped image management
- `ingress2gateway/` - Pre-compiled binaries for offline conversion
- `manifests/` - All Kubernetes manifests for offline installation
- `scripts/` - Automation scripts for offline migration
- `docs/` - Complete documentation
- `demos/` - Demo configurations for testing

## Offline Workflow

1. **Prepare** (online machine) → Pull images, download binaries, pack everything
2. **Transfer** → USB drive or internal artifact registry
3. **Install** (air-gapped cluster) → Load images, apply manifests, migrate

## Important Notes

- All container images must be pre-loaded before starting migration
- Gateway API CRDs are included as local manifests
- ingress2gateway binary is included for offline use
- No curl/wget needed during migration

## Quick Commands

```bash
# Load images in air-gapped environment
cd images && ./load-images.sh

# Install CRDs from local files
cd manifests && ./01-install-gateway-crds.sh

# Deploy Envoy Gateway offline
./02-deploy-envoy-gateway.sh

# Audit existing ingresses
../scripts/audit-ingress.sh

# Run full offline migration
../scripts/offline-migration.sh
```

## Supported Controllers

- Envoy Gateway (primary recommendation)
- NGINX Gateway Fabric

## Support

For offline-specific issues, check `docs/OFFLINE-SPECIFIC.md`
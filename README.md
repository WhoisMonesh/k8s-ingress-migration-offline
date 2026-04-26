# Kubernetes Ingress Migration - Offline/Air-Gapped Edition

A comprehensive, step-by-step guide to migrate from Ingress NGINX to Kubernetes Gateway API in **fully offline/air-gapped environments** with zero downtime.

**Designed for:** Private organizations, banks, government agencies, and any environment without internet connectivity.

## Overview

This repository contains everything needed to perform a complete Ingress NGINX to Gateway API migration without any internet access:

- Pre-downloaded Gateway API CRDs (v1.5.0)
- Envoy Gateway container images + manifests
- ingress2gateway conversion tool binary
- Helm charts for air-gapped installation
- Complete documentation
- Demo manifests for offline testing

## Repository Structure

```
k8s-ingress-migration-offline/
├── README.md                          # This file
├── CLAUDE.md                          # Claude Code guidance
│
├── gateway-api-crds/                  # Gateway API v1.5.0 CRDs (offline)
│   ├── standard-install.yaml          # Standard CRD install manifest
│   ├── experimental-install.yaml      # Experimental channel CRDs
│   └── README.md                      # CRD installation guide
│
├── envoy-gateway/                     # Envoy Gateway (offline installation)
│   ├── values.yaml                    # Helm values for air-gapped
│   ├── envoy-gateway.yaml             # Direct install manifest
│   ├── Chart.yaml                     # Helm chart metadata
│   └── README.md                      # Installation guide
│
├── images/                            # Container images (air-gapped)
│   ├── pull-images.sh                 # Script to pull images for offline use
│   ├── save-images.sh                 # Script to save images to tar
│   ├── load-images.sh                 # Script to load images from tar
│   ├── images-list.txt                # List of required images
│   └── saved/                         # Directory for saved image tar files
│       └── (images-*.tar files)
│
├── ingress2gateway/                   # ingress2gateway tool (offline)
│   ├── ingress2gateway-linux-amd64    # Linux amd64 binary
│   ├── ingress2gateway-windows-amd64.exe  # Windows binary
│   └── README.md                      # Tool usage guide
│
├── manifests/                         # All manifests for offline use
│   ├── 00-prerequisites.sh            # Prerequisites check
│   ├── 01-install-gateway-crds.sh      # Install CRDs from local files
│   ├── 02-deploy-envoy-gateway.sh      # Deploy Envoy Gateway (offline)
│   ├── 03-deploy-nginx-gateway-fabric.sh
│   ├── 04-sample-ingress.yaml         # Sample Ingress for testing
│   ├── 05-converted-httproute.yaml     # Converted HTTPRoute example
│   ├── 06-reference-grant.yaml        # Cross-namespace permissions
│   ├── 07-canary-deployment.yaml      # Canary routing example
│   └── README.md                      # Manifests overview
│
├── scripts/                           # Utility scripts
│   ├── audit-ingress.sh               # Audit existing Ingress resources
│   ├── convert-with-ingress2gateway.sh # Convert Ingress to HTTPRoute
│   ├── validate-migration.sh          # Validate migration health
│   ├── rollback.sh                    # Rollback procedure
│   └── offline-migration.sh           # Complete offline migration runner
│
├── docs/                              # Documentation
│   ├── 01-INGRESS-NGINX-EOL.md        # EOL timeline and security risks
│   ├── 02-GATEWAY-API-INTRODUCTION.md # Gateway API overview
│   ├── 03-COMPARISON.md               # Feature comparison
│   ├── 04-ADVANTAGES-DISADVANTAGES.md # Pros and cons
│   ├── 05-PRECAUTIONS.md              # Safety measures
│   ├── 06-MIGRATION-STRATEGY.md       # Zero-downtime migration plan
│   ├── 07-COEXISTENCE.md              # Running both controllers
│   ├── 08-INGRESS2GATEWAY-TOOL.md     # Conversion tool usage
│   ├── 09-TRAFFIC-SPLITTING.md        # Canary routing
│   ├── 10-HEALTH-VERIFICATION.md      # Validation procedures
│   ├── 11-CONTROLLER-COMPARISON.md    # Controller options
│   ├── 12-DECOMMISSION-INGRESS.md    # Removing Ingress NGINX
│   └── OFFLINE-SPECIFIC.md            # Offline-specific guidance
│
└── demos/                             # Demo configurations
    ├── 01-basic-migration/            # Basic Ingress to HTTPRoute
    ├── 02-traffic-splitting/          # Canary routing demo
    ├── 03-cross-namespace/            # Cross-namespace routing
    ├── 04-tls-termination/           # TLS termination
    └── 05-rewrite-url/               # URL rewrite demo
```

## Quick Start - Offline Migration

### Phase 1: Prepare Offline Package

On a machine with internet access:

```bash
# 1. Clone this repository
git clone https://github.com/WhoisMonesh/k8s-ingress-migration-offline.git
cd k8s-ingress-migration-offline

# 2. Download required images
cd images
./pull-images.sh

# 3. Save images to tar files
./save-images.sh

# 4. Transfer entire folder to air-gapped environment (USB drive)
```

### Phase 2: Air-Gapped Installation

On the air-gapped Kubernetes cluster:

```bash
# 1. Load container images
cd images
./load-images.sh

# 2. Install Gateway API CRDs
cd ../manifests
./01-install-gateway-crds.sh

# 3. Deploy Envoy Gateway (offline)
./02-deploy-envoy-gateway.sh

# 4. Audit existing Ingress resources
../scripts/audit-ingress.sh

# 5. Convert Ingress to HTTPRoute
../scripts/convert-with-ingress2gateway.sh

# 6. Validate migration
../scripts/validate-migration.sh
```

## Offline Preparation Checklist

Before moving to the air-gapped environment, ensure you have:

- [ ] Gateway API CRDs manifests (in `gateway-api-crds/`)
- [ ] Envoy Gateway images loaded or helm chart available
- [ ] ingress2gateway binary for your platform
- [ ] All documentation reviewed
- [ ] Ingress resources audited
- [ ] HTTPRoutes converted and validated
- [ ] Rollback plan documented

## Key Differences: Online vs Offline Migration

| Aspect | Online Migration | Offline Migration |
|--------|------------------|-------------------|
| Image Source | Pulled from registry | Pre-loaded from tar |
| CRD Source | Downloaded from GitHub | Local manifest |
| Tool Installation | `go install` / `helm install` | Pre-downloaded binaries |
| Network | Internet required | Zero network dependency |
| Time | Faster setup | More prep time needed |

## Security Notes for Air-Gapped Environments

1. **Verify image signatures** - Ensure all images are from trusted sources
2. **Use private registry** - Store verified images in your private registry
3. **No security patches** - Without internet, you must pre-patch all CVEs
4. **Audit access** - Restrict cluster access in air-gapped environments

## Migration Timeline (Offline)

| Day | Action |
|-----|--------|
| **Prep** | Prepare offline package, load images, transfer files |
| **Day 1** | Install Gateway API CRDs, deploy Envoy Gateway |
| **Day 2-7** | Convert Ingress resources, validate behavior |
| **Day 7-14** | Parallel testing with both controllers |
| **Day 14** | DNS cutover to Gateway API |
| **Day 15+** | Decommission Ingress NGINX |

## Required Container Images

The following images must be available in your air-gapped registry:

| Image | Version | Purpose |
|-------|---------|---------|
| `envoy-gateway/envoy-gateway` | v1.8.0-rc.0 | Gateway API implementation |
| `envoyproxy/gateway-api` | v1.5.0 | Gateway API CRDs |
| `redis` | 7.2-alpine | Optional metrics backend |

## Documentation Links

- [Ingress NGINX EOL](docs/01-INGRESS-NGINX-EOL.md)
- [Gateway API Introduction](docs/02-GATEWAY-API-INTRODUCTION.md)
- [Migration Strategy](docs/06-MIGRATION-STRATEGY.md)
- [Offline-Specific Guide](docs/OFFLINE-SPECIFIC.md)

## License

MIT
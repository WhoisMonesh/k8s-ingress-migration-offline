# Ingress NGINX End-of-Life (EOL)

**Ingress NGINX reached EOL in March 2026. The repository was archived on March 24, 2026.**

## Timeline and Key Dates

| Milestone | Date |
|-----------|------|
| Initial Retirement Announcement | November 11, 2025 |
| Official Steering & Security Committee Statement | January 29, 2026 |
| Final Release (v1.15.1 / helm-chart-4.15.1) | March 19, 2026 |
| **End-of-Life (EOL)** | **March 2026** |
| Repository Archived | March 24, 2026 |

## Final Release Details

**Version: v1.15.1** (released March 19, 2026)
- Last supported Kubernetes versions: 1.35, 1.34, 1.33, 1.32, 1.31
- Helm chart: 4.15.1

## Why the Project Was Retired

1. **Maintainership gap** - Only 1-2 volunteers working on it in their spare time for years
2. **Security technical debt** - The "snippets" annotations allowed arbitrary NGINX configuration, creating exploitable vulnerabilities
3. **Fundamental design flaws** - Core design decisions made sustainable development impossible
4. **CVE-2025-1974 IngressNightmare** (CVSS 9.8) - Critical vulnerability that exposed the architectural problem

## What Happens After EOL

### Security Risks
- **No security vulnerability patches** - Any new CVEs discovered remain unmitigated
- **CVE-2025-1974 (IngressNightmare)** - CVSS 9.8, remote code execution, remains unpatched for deployments still running ingress-nginx
- Running after EOL leaves you and your users vulnerable to attack

### Compliance Violations
Deployments running ingress-nginx after March 2026 will trigger compliance findings in:
- SOC 2
- PCI-DSS
- ISO 27001
- HIPAA

### Operational Status
- Existing deployments continue to function
- Helm charts and container images remain available (but unmaintained)
- GitHub repositories are read-only (archived March 24, 2026)
- No further releases, bugfixes, or updates

## Supported Versions at EOL

| Ingress NGINX Version | Supported Kubernetes Versions | Helm Chart Version |
|:---------------------:|------------------------------|-------------------|
| **v1.15.x** (final) | 1.35, 1.34, 1.33, 1.32, 1.31 | 4.15.1 |
| **v1.14.x** | 1.34, 1.33, 1.32, 1.31, 1.30 | 4.14.5 |
| **v1.13.x** | older K8s versions | older charts |

**Note:** v1.14.x does NOT support Kubernetes 1.35 - this required v1.15.x.

## Official Announcements

### November 11, 2025 - Initial Retirement Announcement
[Kubernetes Blog: Ingress NGINX Retirement](https://kubernetes.io/blog/2025/11/11/ingress-nginx-retirement/)

### January 29, 2026 - Joint Statement
[Kubernetes Steering and Security Response Committees](https://kubernetes.io/blog/2026/01/29/ingress-nginx-statement/):

> "Best-effort maintenance will continue until March 2026. Afterward, there will be no further releases, no bugfixes, and no updates to resolve any security vulnerabilities that may be discovered."
>
> "To be abundantly clear: choosing to remain with Ingress NGINX after its retirement leaves you and your users vulnerable to attack. None of the available alternatives are direct drop-in replacements. This will require planning and engineering time. Half of you will be affected. You have two months left to prepare."

## Security Vulnerability: CVE-2025-1974 (IngressNightmare)

| CVE ID | Severity | Description |
|--------|----------|-------------|
| CVE-2025-1974 | **CVSS 9.8** | Remote code execution via nginx.ingress.kubernetes.io/configuration-snippet annotation |

This vulnerability allows attackers to inject arbitrary NGINX configuration, leading to remote code execution. It remains **unpatched** for any deployment still running ingress-nginx after March 2026.

## Statistics

- **~19,500** stars on GitHub
- **~8,500** forks
- **~50%** of cloud-native environments relied on this tool (per Datadog research)
- **275** total releases

## Repository Status

The `kubernetes/ingress-nginx` repository has been:
- Set to read-only mode
- Archived (no new issues or PRs accepted)
- Moved to retired state under the kubernetes organization

## Migration Urgency

With only ~2 months between the January 29 statement and the March EOL date, organizations running ingress-nginx had very limited time to migrate. If you are still running ingress-nginx, migration should be your **highest priority**.

## Next Steps

1. [Review Gateway API Introduction](02-GATEWAY-API-INTRODUCTION.md)
2. [See Migration Strategy](06-MIGRATION-STRATEGY.md)
3. [Use ingress2gateway tool](08-INGRESS2GATEWAY-TOOL.md)
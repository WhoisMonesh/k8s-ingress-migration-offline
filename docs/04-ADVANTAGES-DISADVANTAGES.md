# Advantages and Disadvantages of Migration

## Advantages of Migrating to Gateway API

### 1. Active Development and CNCF Support
- Gateway API is an official Kubernetes specification backed by CNCF
- Regular releases with new features and improvements
- Multiple implementations to choose from
- No risk of sudden project retirement

### 2. GA Stability
- Core resources (GatewayClass, Gateway, HTTPRoute) are GA and stable
- Standard channel features are production-ready
- Conformance requirements ensure consistency across implementations

### 3. Role-Based Separation
The three-tier resource model (GatewayClass, Gateway, HTTPRoute) provides clear separation:
- **Infrastructure providers** define GatewayClasses
- **Cluster operators** configure Gateways
- **Application developers** manage HTTPRoutes

This prevents accidental misconfiguration and improves security.

### 4. Cross-Namespace Security via ReferenceGrant
- Explicit grants required for cross-namespace routing
- Prevents implicit security risks present in Ingress NGINX
- "Deny by default" security posture

### 5. Standardized Conformance
- Portable across all Gateway API implementations
- Write once, deploy anywhere (Envoy Gateway, NGINX Gateway Fabric, Istio, Cilium, Kong, etc.)
- Conformance tests ensure consistency

### 6. Rich Native Features

| Feature | Ingress NGINX | Gateway API |
|---------|---------------|-------------|
| Traffic mirroring | Annotation | Native RequestMirror filter |
| Retry policies | Annotation | Native retry policy |
| Timeouts | Annotation | Native HTTPRoute timeouts |
| CORS | Annotation | Native CORS filter (GA v1.5) |
| Header manipulation | Annotations | Native header modifiers |
| Weight-based traffic splitting | Canary annotation | Native backendRefs weights |
| WebSocket | Annotation | Native appProtocol field |

### 7. No Vendor-Specific Annotations
- Gateway API uses typed fields, not annotations
- All fields are part of the spec, not controller-specific
- Self-documenting configuration

### 8. Service Mesh Support (GAMMA)
- HTTPRoutes can target Services directly without ClusterIP
- Works with existing service mesh implementations
- Consistent configuration for both ingress and mesh

### 9. Multi-Mode TLS
- **Passthrough**: TLS passes through to backend
- **Terminate**: TLS terminated at Gateway
- **Origination**: TLS terminated, then re-originated to backend

### 10. Future-Proof Architecture
- Designed for extensibility
- New route types and features can be added
- Community-driven specification

---

## Disadvantages and Challenges

### 1. Not a Drop-In Replacement
- Requires engineering time to migrate
- Learning curve for new resource model
- Cannot simply "switch" - must convert all Ingress resources

### 2. Learning Curve
- New concepts: GatewayClass, Gateway, HTTPRoute, ReferenceGrant
- Different configuration patterns
- Role-based model requires understanding

### 3. Some Features Require Redesign

The following Ingress NGINX features have no direct Gateway API equivalent:

| Feature | Workaround |
|---------|------------|
| `configuration-snippet` | Must redesign application routing |
| `server-snippet` | No equivalent - remove custom nginx config |
| Global rate limiting via ConfigMap | BackendTrafficPolicy (Envoy) or per-route |
| Custom error pages | Implementation-specific |
| OWASP ModSecurity | Implementation-specific WAF |

### 4. ReferenceGrant Complexity
- Cross-namespace routing requires explicit ReferenceGrant resources
- Added configuration step for multi-namespace setups
- Can be confusing initially

### 5. Implementation Choice Matters
- Different implementations have different conformance levels
- Not all features available in all implementations
- Choosing one adds some vendor considerations
- HTTPRoutes are portable, but implementation-specific policies are not

### 6. Controller Conformance Variations

| Implementation | Conformance | Notes |
|----------------|-------------|-------|
| Envoy Gateway | 33-34/35 | Highest, native OIDC+rate limiting |
| NGINX Gateway Fabric | 26/35 | Good for NGINX users |
| Traefik | 14/35 | Lower conformance |
| Istio | Full | Best for Istio users |
| Cilium | Full | Best for Cilium users |

### 7. ingress2gateway Tool Limitations
- Does NOT copy annotations - manual review required
- Emits warnings for untranslatable configuration
- Requires thorough manual review before applying
- "Migration is not a 'one-click' affair"

### 8. Rate Limiting and Auth
- Rate limiting requires BackendTrafficPolicy (Envoy) or implementation-specific
- Authentication (OIDC) available in Envoy Gateway natively but not in all implementations
- ExtAuthFilter required for advanced auth scenarios

### 9. Operational Overhead
- Running two controllers during migration
- Additional monitoring during transition
- Must validate identical behavior

### 10. DNS Considerations
- Must reduce DNS TTL before cutover
- DNS propagation delays
- Need to monitor for issues post-cutover

---

## Summary

### When to Migrate (Advantages)

- You need active security patches and support
- You're building new Kubernetes clusters
- You want standardized, portable configuration
- You need role-based separation for multi-team environments
- You want native service mesh support
- You need advanced traffic management (mirroring, retries, timeouts)
- You're using or planning to use Envoy, Istio, Cilium, or Kong

### Challenges to Prepare For (Disadvantages)

- Learning curve for team
- Some Ingress NGINX features require redesign
- ReferenceGrant adds complexity for cross-namespace routing
- Must choose an implementation (affects portability)
- Manual review required for ingress2gateway output
- Operational overhead during migration

---

## Recommendations

**Migrate if:**
- Security and compliance are priorities
- You have engineering resources available
- You're starting new projects

**Prepare to redesign if you use:**
- `configuration-snippet` or `server-snippet`
- Custom NGINX ConfigMaps
- ModSecurity
- Complex global rate limiting

**Choose Envoy Gateway if:**
- You want highest conformance
- You need native OIDC and rate limiting
- You want 100% open source

**Choose NGINX Gateway Fabric if:**
- Team is familiar with NGINX
- You want familiar config patterns
- You need lower memory footprint

---

## Next Steps

- [Review Precautions](05-PRECAUTIONS.md)
- [See Migration Strategy](06-MIGRATION-STRATEGY.md)
- [Review Controller Comparison](11-CONTROLLER COMPARISON.md)
Namespace - phan tach tai nguyen
ConfigMap / Secret - quan ly config
Deployment - rolling update, probes, resources, security context
Service - ClusterIP + NodePort
Ingress - SSL, rate limiting, path routing
HPA - auto-scaling voi behavior tuy chinh
PDB - dam bao availability
NetworkPolicy - firewall cho Pods
RBAC - ServiceAccount, Role, RoleBinding, ResourceQuota, LimitRange


. Refactor 3 environment: Beta → Staging → Prod
Beta	Staging	Prod
Trigger	Push develop	Push main	Manual approve
Replicas	1	2	3+ (HPA max 20)
Resources	50m/64Mi	100m/128Mi	200m/256Mi
Domain	beta.app.internal	staging.app.internal	app.example.com
DB	Rieng	Rieng (copy prod)	Production

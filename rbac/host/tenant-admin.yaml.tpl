# Host-cluster access for a tenant's admin. Rendered once per tenant (TENANT is replaced).
#
# The tenant admin gets NO cluster-wide rights on the host. They can only:
#   - read their own virtual cluster's kubeconfig secret
#   - port-forward to their own control plane (what `vcluster connect` does)
#   - see their own pods, services, quota and events
# Inside their virtual cluster they are cluster-admin. That split is the whole point:
# full self-service for the team, zero blast radius on the shared host.
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: tenant-admin
  namespace: tenant-TENANT
rules:
  - apiGroups: [""]
    resources: ["secrets"]
    resourceNames: ["vc-TENANT"]
    verbs: ["get"]
  - apiGroups: [""]
    resources: ["pods", "services", "events", "resourcequotas", "limitranges"]
    verbs: ["get", "list", "watch"]
  - apiGroups: [""]
    resources: ["pods/portforward"]
    verbs: ["create"]
  - apiGroups: ["apps"]
    resources: ["statefulsets"]
    verbs: ["get", "list"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: tenant-admin
  namespace: tenant-TENANT
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: tenant-admin
subjects:
  - apiGroup: rbac.authorization.k8s.io
    kind: User
    name: TENANT-admin

#!/usr/bin/env bash
# Applies access control on two levels:
#   1. host cluster: each tenant admin can only reach their own namespace
#   2. inside each virtual cluster: developer and auditor roles
source "$(dirname "$0")/lib.sh"
need kubectl vcluster

for tenant in "${TENANTS[@]}"; do
  info "Host RBAC for '$tenant' (user: ${tenant}-admin)"
  sed "s/TENANT/${tenant}/g" "${ROOT_DIR}/rbac/host/tenant-admin.yaml.tpl" | kubectl apply -f -

  info "Tenant RBAC inside '$tenant'"
  vk "$tenant" apply -f "${ROOT_DIR}/rbac/tenant/roles.yaml"
done

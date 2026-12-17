#!/usr/bin/env bash
# Deletes every tenant cluster and the local host cluster.
source "$(dirname "$0")/lib.sh"

for tenant in "${TENANTS[@]}"; do
  info "Deleting tenant '$tenant'"
  vcluster delete "$tenant" -n "$(host_ns "$tenant")" --delete-namespace 2>/dev/null || true
done

info "Deleting host cluster '${HOST_CLUSTER}'"
kind delete cluster --name "${HOST_CLUSTER}" || true
rm -rf "${STATE_DIR}"

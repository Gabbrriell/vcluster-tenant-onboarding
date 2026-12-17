#!/usr/bin/env bash
# Deploys the same sample app into every tenant, the way each team would on day one.
source "$(dirname "$0")/lib.sh"
need vcluster

for tenant in "${TENANTS[@]}"; do
  info "Deploying sample workloads into '$tenant'"
  vk "$tenant" apply -f "${ROOT_DIR}/workloads/web.yaml"
  vk "$tenant" -n apps rollout status deployment/web --timeout=180s
  vk "$tenant" -n apps wait --for=condition=Ready pod/client --timeout=180s
done

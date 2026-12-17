#!/usr/bin/env bash
# Creates one virtual cluster per folder in tenants/ and records how long each took.
# Provisioning time is one of the KPIs in docs/success-plan-template.md.
source "$(dirname "$0")/lib.sh"
need kubectl vcluster

TIMES_FILE="${STATE_DIR}/provisioning.csv"
[[ -f "$TIMES_FILE" ]] || echo "tenant,seconds" > "$TIMES_FILE"

for tenant in "${TENANTS[@]}"; do
  ns="$(host_ns "$tenant")"

  if kubectl get statefulset "$tenant" -n "$ns" >/dev/null 2>&1; then
    info "Tenant '$tenant' already exists in namespace '$ns', skipping"
    continue
  fi

  info "Creating tenant cluster '$tenant' in host namespace '$ns'"
  start=$(date +%s)

  vcluster create "$tenant" \
    --namespace "$ns" \
    --values "${ROOT_DIR}/tenants/${tenant}/vcluster.yaml" \
    --chart-version "${VCLUSTER_VERSION}" \
    --connect=false

  kubectl rollout status statefulset/"$tenant" -n "$ns" --timeout=300s
  # Ready means the tenant's own API server answers, not just that the pod started.
  until vk "$tenant" get namespaces >/dev/null 2>&1; do sleep 3; done

  secs=$(( $(date +%s) - start ))
  echo "${tenant},${secs}" >> "$TIMES_FILE"
  info "Tenant '$tenant' ready in ${secs}s"
done

vcluster list

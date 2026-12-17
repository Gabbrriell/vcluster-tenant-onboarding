#!/usr/bin/env bash
# Shared helpers for the demo scripts.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_DIR="${ROOT_DIR}/.state"
mkdir -p "${STATE_DIR}"

HOST_CLUSTER="${HOST_CLUSTER:-vcluster-demo}"
VCLUSTER_VERSION="${VCLUSTER_VERSION:-0.37.8}"

# Every folder under tenants/ is one tenant (one virtual cluster).
TENANTS=()
for d in "${ROOT_DIR}"/tenants/*/; do
  TENANTS+=("$(basename "$d")")
done

host_ns() { echo "tenant-$1"; }

# Run kubectl inside a tenant's virtual cluster.
# vcluster connect opens a short-lived port-forward, runs the command, and closes it.
vk() {
  local tenant="$1"; shift
  vcluster connect "$tenant" -n "$(host_ns "$tenant")" --update-current=false -- kubectl "$@"
}

c_green=$'\033[32m'; c_red=$'\033[31m'; c_blue=$'\033[34m'; c_off=$'\033[0m'
info() { echo "${c_blue}==>${c_off} $*"; }

PASSED=0; FAILED=0
pass() { echo "  ${c_green}PASS${c_off} $*"; PASSED=$((PASSED + 1)); }
fail() { echo "  ${c_red}FAIL${c_off} $*"; FAILED=$((FAILED + 1)); }

need() {
  for bin in "$@"; do
    command -v "$bin" >/dev/null 2>&1 || { echo "missing required tool: $bin" >&2; exit 1; }
  done
}

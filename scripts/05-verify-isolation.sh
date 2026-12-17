#!/usr/bin/env bash
# Proves the isolation model with concrete checks, the way you would in an
# operational readiness review before a customer puts real teams on the platform.
# Exits non-zero if any check fails, so CI catches regressions.
source "$(dirname "$0")/lib.sh"
need kubectl vcluster

A="${TENANTS[0]}"; B="${TENANTS[1]}"
NS_A="$(host_ns "$A")"; NS_B="$(host_ns "$B")"

says_yes() { grep -qx "yes" <<<"$(cat | tr -d '\r' | tail -n 1)"; }

expect_can()    { local who="$1"; shift; if "$@" 2>/dev/null | says_yes; then pass "$who CAN $DESC"; else fail "$who should be able to $DESC"; fi; }
expect_cannot() { local who="$1"; shift; if "$@" 2>/dev/null | says_yes; then fail "$who should NOT be able to $DESC"; else pass "$who cannot $DESC"; fi; }

# ---------------------------------------------------------------------------
info "1. Control plane isolation: each tenant has its own API server"
vk "$B" create namespace "private-to-${B}" >/dev/null 2>&1 || true
if vk "$A" get namespaces -o name | grep -q "private-to-${B}"; then
  fail "$A can see a namespace created in $B"
else
  pass "$A cannot see namespaces created inside $B"
fi
if vk "$B" get namespaces -o name | grep -q "private-to-${B}"; then
  pass "$B sees its own namespace"
else
  fail "$B cannot see its own namespace"
fi

# ---------------------------------------------------------------------------
info "2. Workload syncing: tenant pods run on the host, renamed and fenced into one namespace"
synced=$(kubectl get pods -n "$NS_A" -o name | grep -c -- "-x-apps-x-${A}" || true)
if (( synced > 0 )); then
  pass "$synced pods from '$A' are running in host namespace '$NS_A' (e.g. $(kubectl get pods -n "$NS_A" -o name | grep -m1 -- "-x-apps-x-${A}" | cut -d/ -f2))"
else
  fail "no synced pods from '$A' found in '$NS_A'"
fi

# ---------------------------------------------------------------------------
info "3. Network isolation"
if vk "$A" -n apps exec client -- wget -q -O- -T 5 http://web.apps.svc.cluster.local 2>/dev/null | grep -q "nginx"; then
  pass "$A client reaches its own service"
else
  fail "$A client cannot reach its own service"
fi

b_svc=$(kubectl get svc -n "$NS_B" -o name | grep -m1 -- "web-x-apps-x-${B}" | cut -d/ -f2)
b_ip=$(kubectl get svc "$b_svc" -n "$NS_B" -o jsonpath='{.spec.clusterIP}')
b_pod_ip=$(kubectl get pods -n "$NS_B" -o custom-columns='N:.metadata.name,IP:.status.podIP' --no-headers \
  | grep -- "^web-.*-x-apps-x-${B}" | head -n 1 | awk '{print $2}')
for target in "$b_ip" "$b_pod_ip"; do
  [[ -z "$target" ]] && { fail "could not look up a $B address to test against"; continue; }
  # Control: B itself can reach this address, so a block from A means isolation, not a bad IP.
  if ! vk "$B" -n apps exec client -- wget -q -O- -T 5 "http://${target}" 2>/dev/null | grep -q "nginx"; then
    fail "$B cannot reach its own address ${target}, network test is inconclusive"
    continue
  fi
  if vk "$A" -n apps exec client -- wget -q -O- -T 5 "http://${target}" 2>/dev/null | grep -q "nginx"; then
    fail "$A reached $B at ${target}"
  else
    pass "$A is blocked from $B at ${target}"
  fi
done

# ---------------------------------------------------------------------------
info "4. Resource quota: a tenant cannot take more than its share of the host"
vk "$A" apply -f "${ROOT_DIR}/workloads/greedy-pod.yaml" >/dev/null
sleep 20
if kubectl get pod "greedy-x-apps-x-${A}" -n "$NS_A" >/dev/null 2>&1; then
  fail "oversized pod was created on the host"
else
  pass "oversized pod (8 CPU) was refused by the host quota for '$A'"
fi
vk "$A" delete -f "${ROOT_DIR}/workloads/greedy-pod.yaml" --wait=false >/dev/null 2>&1 || true
kubectl get resourcequota -n "$NS_A" -o custom-columns='QUOTA:.metadata.name,CPU USED:.status.used.requests\.cpu,CPU HARD:.status.hard.requests\.cpu,PODS USED:.status.used.count/pods,PODS HARD:.status.hard.count/pods' | sed 's/^/    /'

# ---------------------------------------------------------------------------
info "5. RBAC inside the tenant cluster"
DEV="system:serviceaccount:apps:developer"; AUD="system:serviceaccount:apps:auditor"
DESC="create deployments in apps";      expect_can    developer vk "$A" auth can-i create deployments -n apps --as "$DEV"
DESC="delete namespaces";               expect_cannot developer vk "$A" auth can-i delete namespaces --as "$DEV"
DESC="read secrets in kube-system";     expect_cannot developer vk "$A" auth can-i get secrets -n kube-system --as "$DEV"
DESC="list pods in all namespaces";     expect_can    auditor   vk "$A" auth can-i list pods -A --as "$AUD"
DESC="read secrets in apps";            expect_cannot auditor   vk "$A" auth can-i get secrets -n apps --as "$AUD"
DESC="create deployments in apps";      expect_cannot auditor   vk "$A" auth can-i create deployments -n apps --as "$AUD"

# ---------------------------------------------------------------------------
info "6. RBAC on the host cluster"
ADMIN="${A}-admin"
DESC="read its own kubeconfig secret";  expect_can    "$ADMIN" kubectl auth can-i get "secret/vc-${A}" -n "$NS_A" --as "$ADMIN"
DESC="port-forward to its own control plane"; expect_can "$ADMIN" kubectl auth can-i create pods --subresource=portforward -n "$NS_A" --as "$ADMIN"
DESC="read the ${B} kubeconfig secret";   expect_cannot "$ADMIN" kubectl auth can-i get "secret/vc-${B}" -n "$NS_B" --as "$ADMIN"
DESC="list host nodes";                 expect_cannot "$ADMIN" kubectl auth can-i list nodes --as "$ADMIN"
DESC="delete pods in its host namespace"; expect_cannot "$ADMIN" kubectl auth can-i delete pods -n "$NS_A" --as "$ADMIN"

# ---------------------------------------------------------------------------
echo
echo "Result: ${PASSED} passed, ${FAILED} failed"
(( FAILED == 0 ))

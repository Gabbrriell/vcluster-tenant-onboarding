#!/usr/bin/env bash
# Creates the "host" cluster: the real Kubernetes cluster all tenant clusters run on.
# In a customer environment this is their EKS/GKE/AKS/bare-metal cluster.
source "$(dirname "$0")/lib.sh"
need docker kind kubectl

if kind get clusters 2>/dev/null | grep -qx "${HOST_CLUSTER}"; then
  info "Host cluster '${HOST_CLUSTER}' already exists, reusing it"
else
  info "Creating host cluster '${HOST_CLUSTER}' with kind"
  # kindnet enforces NetworkPolicy (kind >= 0.24), which the isolation checks rely on.
  kind create cluster --name "${HOST_CLUSTER}" --wait 120s
fi

kubectl config use-context "kind-${HOST_CLUSTER}" >/dev/null
kubectl get nodes -o wide

# vcluster-tenant-onboarding

[![e2e](https://github.com/Gabbrriell/vcluster-tenant-onboarding/actions/workflows/e2e.yaml/badge.svg)](https://github.com/Gabbrriell/vcluster-tenant-onboarding/actions/workflows/e2e.yaml)

A hands-on multi-tenant Kubernetes setup with [vCluster](https://github.com/loft-sh/vcluster), packaged the way a Customer Success Engineer would onboard a customer: working setup and isolation proof on the technical side, plus a runbook, success plan and a health report to bring to the QBR.

Two internal teams, `payments` and `ml-research`, each get their own virtual cluster on one shared host cluster. Then a script proves they're isolated, and another turns live cluster data into an adoption report with expansion and churn-risk flags.

## What's inside

| Path | What it is |
|---|---|
| `tenants/*/vcluster.yaml` | One folder per tenant: quota, limit range and network policy |
| `rbac/host/` | Host access for tenant admins: their own namespace only |
| `rbac/tenant/` | Developer and auditor roles applied inside each virtual cluster |
| `scripts/05-verify-isolation.sh` | 18 pass/fail checks across control plane, network, quota and RBAC |
| `scripts/06-tenant-report.py` | Tenant health and adoption report with automatic CS flags |
| `docs/architecture.md` | How isolation works, design decisions, Day 2 operations |
| `docs/onboarding-runbook.md` | Sales handoff to project close, with exit criteria per phase |
| `docs/success-plan-template.md` | Objectives, KPIs with baselines, risks, expansion signals, renewal timeline |
| `.github/workflows/e2e.yaml` | Runs the full demo on every push and weekly |

## How it works

```mermaid
flowchart LR
  subgraph Host["Host cluster"]
    A["tenant-payments<br/>vCluster + synced pods<br/>quota · netpol"]
    B["tenant-ml-research<br/>vCluster + synced pods<br/>quota · netpol"]
  end
  TA["payments team"] -->|cluster-admin| A
  TB["ml-research team"] -->|cluster-admin| B
  A -. blocked .- B
```

Each team gets full admin inside its own virtual cluster (namespaces, CRDs, RBAC) while the host only sees pods and services in one namespace per tenant. That's where quota, network policy and host RBAC are enforced. More detail in [docs/architecture.md](docs/architecture.md).

## Run it

**Requirements:** Docker, [kind](https://kind.sigs.k8s.io/), kubectl, the [vcluster CLI](https://www.vcluster.com/docs/vcluster/), make and Python 3. On Windows, run everything inside WSL2 with Docker Desktop's WSL integration turned on.

```bash
make all     # host cluster → tenants → RBAC → workloads → verify → report
make down    # delete everything
```

Or step by step: `make up`, `make tenants`, `make rbac`, `make workloads`, `make verify`, `make report`.

Adding a tenant is just adding a folder: copy `tenants/payments` to `tenants/<new-team>`, adjust the quota and run `make tenants rbac`.

## What the verify script checks

1. **Control plane:** a namespace created in one tenant is invisible to the other.
2. **Syncing:** tenant pods run on the host, renamed and fenced into the tenant namespace.
3. **Network:** a tenant reaches its own service but is blocked from the other tenant's service IP and pod IP. A control check confirms each address works from its owner first, so a block means isolation, not a wrong IP.
4. **Quota:** an 8-CPU pod is accepted by the tenant's API server but refused by the host quota.
5. **RBAC inside the tenant:** developers deploy only in `apps`, auditors read everything except secrets.
6. **RBAC on the host:** a tenant admin can reach only its own kubeconfig and control plane, never another tenant or the nodes.

## The tenant report

`make report` writes `.state/tenant-report.md` ([example from CI](examples/sample-tenant-report.md)): provisioning time, namespaces, deployments, running pods and quota usage per tenant, plus flags:

- **Expansion signal:** a tenant above 80% of any quota. Time for a capacity or tier conversation.
- **Adoption risk:** low usage with almost nothing deployed. Time for an enablement session.
- **Health risk:** a control plane that isn't ready.

In CI the report is published to the job summary on every run.

## Why I built this

I've spent the last few years in retention and account management: renewals, QBRs, onboarding enterprise accounts and spotting churn early. I built this to go deeper on the technical side of that work for Kubernetes platforms: how tenant isolation actually holds up, what breaks during onboarding, and how to turn cluster data into numbers a customer's leadership cares about.

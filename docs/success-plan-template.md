# Customer success plan

> A living document. Review it in every check-in, update it after every QBR, and use it to build the renewal case. Example values are filled in for a fictional customer to show the level of detail expected.

**Customer:** Acme Corp (example)
**Contract:** Enterprise tier · 25 tenant clusters · renews 2027-09-30
**Last updated:** YYYY-MM-DD

## 1. Stakeholders

| Name | Role | Cares about | Cadence |
|---|---|---|---|
| (exec sponsor) | VP Engineering | Platform cost, engineering velocity | QBR / EBR |
| (champion) | Platform Engineering Lead | Self-service, fewer tickets, stability | Weekly → monthly |
| (hands-on) | Platform engineers | Day 2 ops, upgrades, docs | Shared Slack |
| (security) | Security architect | Isolation, audit, compliance | Architecture reviews |

## 2. Business objectives

Why they bought, in their words. 2-3 at most.

1. Cut the time to give a team its own cluster from weeks to minutes.
2. Reduce cloud spend from dozens of underused dedicated clusters.
3. Let ML teams share GPU nodes safely instead of each team owning idle GPUs.

## 3. KPIs

| KPI | Baseline | Target | Current | Source |
|---|---|---|---|---|
| Time to provision an isolated cluster | 2-3 weeks (ticket + new cluster) | < 5 minutes | | Tenant report, provisioning time |
| Active tenant clusters | 0 | 20 by month 6 | | Tenant report |
| Teams self-serving without platform tickets | 0% | 80% | | Customer ticket system |
| Dedicated clusters decommissioned | 0 | 15 | | Customer cloud bill |
| Average quota utilization per tenant | n/a | 40-80% | | Tenant report |

A KPI without a baseline can't prove value at renewal. Capture baselines in the kickoff, not at the QBR.

## 4. Adoption milestones

| Milestone | Target date | Status |
|---|---|---|
| Pilot tenant passes isolation checks | Week 2 | |
| SSO connected, first team self-serving | Week 3 | |
| Operational readiness review done | Week 4 | |
| 5 production tenants | Month 2 | |
| First dedicated cluster decommissioned | Month 3 | |
| GPU tenants for ML teams | Month 4 | |
| 20 tenants, 80% self-serve | Month 6 | |

## 5. Risks

| Risk | Signal | Impact | Mitigation | Owner |
|---|---|---|---|---|
| Champion leaves | No reply for 2+ weeks, new names on calls | High | Build relationships with 2+ engineers and the sponsor | CSE |
| Low adoption after onboarding | Tenant count flat, low quota usage | High | Enablement session per team, find blocked use cases | CSE |
| Platform team overloaded | Integrations phase slipping | Medium | Offer a working session, prioritize GitOps first | CSE + SE |
| Security review stalls rollout | Open questions on isolation | Medium | Share verify script results and architecture doc | CSE |

## 6. Expansion signals to watch

- Tenants sustained above 80% of quota (capacity or tier conversation)
- New teams asking for tenants outside the original scope
- GPU or AI/ML workloads appearing (strong fit for the AI infrastructure offering)
- New host clusters or regions being added
- Requests for features in a higher tier (SSO, audit logs, private nodes, support SLA)

Bring these to the AE with account context, not just as a pipeline line.

## 7. Renewal timeline

| When | What |
|---|---|
| T-120 days | Internal health review: KPIs, risks, usage trend |
| T-90 days | Value review with the champion: KPI results against baseline |
| T-60 days | EBR with the sponsor: outcomes, next year's plan, expansion proposal |
| T-30 days | Commercials finalized with the AE |

## 8. Meeting log

| Date | Type | Key outcomes | Follow-ups |
|---|---|---|---|
| | Kickoff | | |

# Customer onboarding runbook

From signed contract to a platform team running tenants in production. Each phase has an owner, a short checklist and exit criteria. A phase isn't done until its exit criteria are met.

Target: first production tenant live within **30 days** of kickoff.

---

## Phase 0: Sales handoff (before kickoff)

**Owner:** CSE, with the AE and SE

- [ ] Read the AE's notes and the SE's proof-of-value results
- [ ] Confirm the business reason they bought (cost, speed, isolation, AI/GPU sharing)
- [ ] Confirm contract scope: tier, tenant count, support level, renewal date
- [ ] Identify stakeholders: executive sponsor, platform lead, hands-on engineers, security contact
- [ ] Note any promises made during the sale

**Exit:** the CSE can explain in two sentences why the customer bought and what success looks like to their sponsor.

## Phase 1: Kickoff (week 1)

**Owner:** CSE

- [ ] Kickoff call: introductions, goals, timeline, communication channel (shared Slack)
- [ ] Agree on 2-3 measurable objectives and fill in the [success plan](success-plan-template.md)
- [ ] Agree on a meeting cadence (weekly during onboarding, then monthly and quarterly)
- [ ] Share this runbook and the dates for each phase

**Exit:** success plan has objectives, KPIs with baselines and named owners on both sides.

## Phase 2: Architecture workshop (week 1-2)

**Owner:** CSE, SE for complex environments

- [ ] Map the host clusters: distro, version, node pools, CNI, storage classes, GPU nodes
- [ ] Choose the tenancy model per tenant type: shared nodes, dedicated node pools or private nodes
- [ ] Confirm the CNI enforces NetworkPolicy (otherwise network isolation is silently off)
- [ ] Decide the tenant data store (embedded vs external) and backup approach
- [ ] Define the tenant template: quota, limit range, network policy, synced resources
- [ ] Plan identity: SSO/OIDC provider, groups, who gets which role

**Exit:** a written architecture decision the customer's platform lead has signed off on.

## Phase 3: Installation (week 2)

**Owner:** customer platform team, CSE on the call

- [ ] Install the platform on the first host cluster
- [ ] Create one pilot tenant from the agreed template
- [ ] Run the isolation checks (`scripts/05-verify-isolation.sh` in this repo) and share the results
- [ ] Record the provisioning time as the first KPI data point

**Exit:** pilot tenant passes every isolation check.

## Phase 4: Access setup (week 2-3)

**Owner:** customer platform team, CSE reviews

- [ ] Connect SSO and map groups to tenant admin, developer and auditor roles
- [ ] Apply host RBAC so tenant admins can only reach their own namespace
- [ ] Test with a real (non-admin) user from the pilot team, not only with admin accounts

**Exit:** a pilot team member can log in and deploy with their own identity, and can't reach anything outside their tenant.

## Phase 5: Integrations (week 3)

**Owner:** customer platform team, CSE supports

- [ ] GitOps (Argo CD or Flux) deploying into tenants
- [ ] Monitoring and logging: control plane health, syncer errors, quota usage per tenant
- [ ] CI pipelines pointing at tenant clusters instead of shared namespaces
- [ ] Self-service: how a new team requests a tenant (ticket, portal, PR to a templates repo)

**Exit:** a new tenant can be requested and created without the CSE involved.

## Phase 6: Operational readiness review (week 4)

**Owner:** CSE

- [ ] Walk through the Day 2 checklist in [architecture.md](architecture.md): upgrades, backups, monitoring, capacity, offboarding
- [ ] Confirm the escalation path and support channels
- [ ] Run a failure drill: delete a tenant control plane pod and watch it recover
- [ ] Review open risks and feature requests, log them for Product

**Exit:** customer platform lead confirms they can run the platform without us on the call.

## Phase 7: Project close (week 4-5)

**Owner:** CSE

- [ ] Recap call with the executive sponsor: objectives, KPIs against baseline, what's next
- [ ] Update the success plan with the next milestones (more teams, more clusters, new use cases)
- [ ] Book the first QBR
- [ ] Hand over from onboarding cadence to steady-state cadence

**Exit:** sponsor agrees onboarding objectives were met, and the next 90 days are planned.

---

## Common onboarding issues

| Symptom | Likely cause | Fix |
|---|---|---|
| Pods stuck in the tenant, nothing on the host | Host quota rejected the pod | `kubectl get events -n tenant-<name>` on the host, adjust quota or pod size |
| "must specify limits" errors | Quota on without a LimitRange | Enable `policies.limitRange` in the tenant template |
| Tenants can reach each other | CNI doesn't enforce NetworkPolicy | Switch or configure the CNI, re-run the verify script |
| `vcluster connect` fails for a tenant admin | Host Role missing port-forward or secret access | Compare with `rbac/host/tenant-admin.yaml.tpl` |
| Slow tenant creation | Image pulls on first install | Pre-pull or mirror images to the customer's registry |

#!/usr/bin/env python3
"""Tenant health and adoption report.

Pulls live numbers from the host cluster and each virtual cluster, then writes a
Markdown report a Customer Success Engineer can drop into a QBR or success plan:
provisioning time, adoption (namespaces, deployments, running pods), quota usage,
and automatic flags for expansion signals and adoption risk.

Usage: python3 scripts/06-tenant-report.py [--out .state/tenant-report.md]
"""
import argparse
import csv
import json
import subprocess
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STATE = ROOT / ".state"

# Thresholds for the automatic CS flags.
EXPANSION_AT = 0.80   # quota usage at or above this is an expansion conversation
LOW_ADOPTION_AT = 0.10  # usage below this, with few deployments, is an adoption risk


def run(cmd):
    out = subprocess.run(cmd, capture_output=True, text=True, check=True)
    return out.stdout


def host(*args):
    return run(["kubectl", *args])


def tenant(name, *args):
    return run(["vcluster", "connect", name, "-n", f"tenant-{name}", "--", "kubectl", *args])


def names(output, kind):
    """Object names from `kubectl get -o name`, ignoring any CLI warnings mixed into stdout."""
    prefix = f"{kind}/"
    return [line.strip()[len(prefix):] for line in output.splitlines() if line.strip().startswith(prefix)]


def parse_cpu(v):
    v = str(v)
    return float(v[:-1]) / 1000 if v.endswith("m") else float(v)


def parse_mem(v):
    v = str(v)
    units = {"Ki": 2**10, "Mi": 2**20, "Gi": 2**30, "Ti": 2**40,
             "k": 1e3, "M": 1e6, "G": 1e9}
    for suffix, mult in units.items():
        if v.endswith(suffix):
            return float(v[: -len(suffix)]) * mult
    return float(v)


def pct(used, hard):
    return used / hard if hard else 0.0


def provisioning_times():
    f = STATE / "provisioning.csv"
    if not f.exists():
        return {}
    with f.open() as fh:
        return {row["tenant"]: int(row["seconds"]) for row in csv.DictReader(fh)}


def collect(name, times):
    ns = f"tenant-{name}"
    sts = json.loads(host("get", "statefulset", name, "-n", ns, "-o", "json"))
    created = datetime.fromisoformat(sts["metadata"]["creationTimestamp"].replace("Z", "+00:00"))
    ready = sts["status"].get("readyReplicas", 0) >= 1

    namespaces = names(tenant(name, "get", "ns", "-o", "name"), "namespace")
    user_ns = [n for n in namespaces if not n.startswith("kube-") and n != "default"]
    # Count the team's own deployments, not vCluster's DNS in kube-system.
    deploy_ns = names(tenant(name, "get", "deploy", "-A", "-o",
                             'jsonpath={range .items[*]}deployment/{.metadata.namespace}{"\\n"}{end}'),
                      "deployment")
    deployments = sum(1 for ns_ in deploy_ns if not ns_.startswith("kube-"))

    pods = json.loads(host("get", "pods", "-n", ns, "-o", "json"))["items"]
    workload_pods = [p for p in pods
                     if "-x-" in p["metadata"]["name"]
                     and "-x-kube-system-x-" not in p["metadata"]["name"]
                     and p["status"].get("phase") == "Running"]

    quotas = json.loads(host("get", "resourcequota", "-n", ns, "-o", "json"))["items"]
    q = quotas[0]["status"] if quotas else {"hard": {}, "used": {}}
    hard, used = q.get("hard", {}), q.get("used", {})
    usage = {
        "cpu": pct(parse_cpu(used.get("requests.cpu", 0)), parse_cpu(hard.get("requests.cpu", 0))),
        "memory": pct(parse_mem(used.get("requests.memory", 0)), parse_mem(hard.get("requests.memory", 0))),
        "pods": pct(float(used.get("count/pods", 0)), float(hard.get("count/pods", 0))),
    }

    return {
        "name": name,
        "ready": ready,
        "age_days": (datetime.now(timezone.utc) - created).days,
        "provision_s": times.get(name),
        "namespaces": user_ns,
        "deployments": deployments,
        "running_pods": len(workload_pods),
        "usage": usage,
        "hard": hard,
    }


def flags(t):
    notes = []
    if not t["ready"]:
        notes.append("**Health risk:** control plane not ready. Open a support case and inform the customer before they notice.")
    peak_key = max(t["usage"], key=t["usage"].get)
    peak = t["usage"][peak_key]
    if peak >= EXPANSION_AT:
        notes.append(f"**Expansion signal:** {peak_key} quota at {peak:.0%}. Review capacity with the team lead; candidate for a quota increase or tier upgrade.")
    elif peak < LOW_ADOPTION_AT and t["deployments"] <= 1:
        notes.append(f"**Adoption risk:** peak quota usage only {peak:.0%} with {t['deployments']} deployment(s). Schedule an enablement session and confirm the team's first use case.")
    if not notes:
        notes.append("Healthy. Steady usage within quota, no action needed this cycle.")
    return notes


def render(tenants):
    now = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    lines = [
        "# Tenant Health & Adoption Report",
        "",
        f"Generated {now} from live cluster data.",
        "",
        "## Summary",
        "",
        "| Tenant | Status | Provisioned in | Namespaces | Deployments | Running pods | CPU quota | Memory quota | Pod quota |",
        "|---|---|---|---|---|---|---|---|---|",
    ]
    for t in tenants:
        prov = f"{t['provision_s']}s" if t["provision_s"] is not None else "n/a"
        u = t["usage"]
        lines.append(
            f"| {t['name']} | {'Ready' if t['ready'] else 'NOT READY'} | {prov} | "
            f"{len(t['namespaces'])} | {t['deployments']} | {t['running_pods']} | "
            f"{u['cpu']:.0%} | {u['memory']:.0%} | {u['pods']:.0%} |"
        )

    times = [t["provision_s"] for t in tenants if t["provision_s"] is not None]
    if times:
        lines += ["", f"Average time to a ready, isolated tenant cluster: **{sum(times) / len(times):.0f}s**."]

    lines += ["", "## Customer Success notes", ""]
    for t in tenants:
        lines.append(f"### {t['name']}")
        lines += [f"- {n}" for n in flags(t)]
        lines.append("")
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default=str(STATE / "tenant-report.md"))
    args = parser.parse_args()

    times = provisioning_times()
    names = sorted(p.name for p in (ROOT / "tenants").iterdir() if p.is_dir())
    report = render([collect(n, times) for n in names])

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(report + "\n")
    print(report)
    print(f"\nSaved to {out}")


if __name__ == "__main__":
    main()

.PHONY: all up tenants rbac workloads verify report down

all: up tenants rbac workloads verify report

up:
	bash scripts/01-host-cluster.sh

tenants:
	bash scripts/02-create-tenants.sh

rbac:
	bash scripts/03-apply-rbac.sh

workloads:
	bash scripts/04-deploy-workloads.sh

verify:
	bash scripts/05-verify-isolation.sh

report:
	python3 scripts/06-tenant-report.py

down:
	bash scripts/99-teardown.sh

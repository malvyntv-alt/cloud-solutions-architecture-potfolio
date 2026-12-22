# Grove validation

[Project overview](../README.md) / [Architecture](architecture/README.md)

## Evidence and boundaries

| Area | Recorded local results | Still unverified |
| --- | --- | --- |
| [Application](../microservices/README.md) | 18 tests across Catalog, Cart and Orders, plus a six-service journey using emulated AWS dependencies | Live Cognito, AWS permissions and event delivery |
| [Storefront](../frontend/README.md) | Production build and browser walkthroughs for desktop checkout and mobile seller inventory | Hosted storefront and real sign-in |
| [Infrastructure](../infrastructure/environments/) | 14 Terraform tests and dev plans against empty state | Deployment, load behavior and failover |
| [Recovery](../docs/runbooks/recovery.md) | Four [backup checker tests](../tests/test_backups.py) | Restore rehearsal, recovery time and data loss |
| [Security](../docs/runbooks/checkov.md) | 397 Checkov checks passed and 54 failed | Finding resolution and clean rescan |

The [dev cost model](../docs/cost-optimization.md) estimates **$174.39 per month** for six running services before usage-dependent costs. The local demo exercises the shopping journey without provisioning AWS resources.

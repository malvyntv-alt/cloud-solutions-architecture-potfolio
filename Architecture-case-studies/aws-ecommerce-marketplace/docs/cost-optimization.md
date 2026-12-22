# Why Grove runs locally

[Project overview](../README.md) / [Plan evidence, assumptions and pricing links](runbooks/dev-preflight.md)

The portfolio needs a repeatable seller-to-checkout demonstration. Docker runs all six APIs with PostgreSQL and emulated AWS dependencies. This avoids recurring AWS infrastructure charges for the demo while leaving cloud integration unverified.

## What drives the estimate?

The December 2026 dev preflight models 730 hours in us-east-1. Each row is an alternative configuration. These partial estimates exclude usage-dependent charges and are neither invoices nor spending limits.

| Dev configuration | Modeled monthly USD | What the extra spend buys |
| --- | ---: | --- |
| Lightweight, zero tasks | $61.93 | Base infrastructure including NAT, IPv4, internal load balancer, WAF and keys |
| Full, zero tasks | $118.73 | Adds $56.80 for the data tier and related key and secret |
| Full, six tasks | $174.39 | Adds $55.66 for six Fargate tasks and four secrets |

**Scaling tasks to zero leaves about 68% of the modeled cost.** The full idle configuration retains Aurora, RDS Proxy and Valkey. Even the lightweight configuration retains $36.50 for NAT and its public IPv4 address and about $16.43 for the load balancer. Neither idle configuration serves checkout.

## If cloud validation becomes necessary

1. Choose one question for a short test, such as whether a signed request reaches Orders through the private load balancer. Price the required dependencies again, including storage, transfer, processing, logging and backup costs.
2. Investigate omitting Valkey in dev. The current checkout path does not depend on it. Verify the Terraform dependencies and rerun the journey before counting the modeled $6.13 monthly reduction.
3. For a disposable test, agree on a budget, owner and end time. Review the plan before creating anything. Afterward verify which resources remain, especially snapshots, logs and retained storage.

The $112.46 difference between full service and lightweight dev removes application capability. It is not a measured saving for an equivalent workload.

# Grove Well-Architected review

[Project overview](../README.md) / [Design decisions](decisions/README.md)

This self-assessment uses the [six pillars of the AWS Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/definitions.html). Evidence comes from local tests, source code and proposed infrastructure. No deployed workload was assessed.

| Pillar | Evidence | Next validation |
| --- | --- | --- |
| Operational excellence | [Delivery runbook](runbooks/delivery.md) separates image publication from Terraform rollout. | Trace a commit SHA through a release and rehearse a rollback to a known image. Record service health before and after. |
| Security | [Service permissions](../infrastructure/modules/03_iam/main.tf) and [Checkov review](runbooks/checkov.md) expose the permission model and 54 failed checks. | Triage each failure, document the disposition and rescan. Verify a shopper cannot edit another seller's inventory through the direct API. |
| Reliability | [Orders](../microservices/orders/README.md) uses durable delivery work. [Regional recovery](runbooks/recovery.md) relies on backup copies. | Replay duplicate events and run a timed restore. Measure elapsed time to a verified checkout and the age of the last recovered order. |
| Performance efficiency | [Checkout](../microservices/orders/db.py) locks inventory rows. Contention can concentrate on one popular product. | Compare p95 checkout latency, lock waits and errors for one hot listing versus many listings at equal concurrency. Verify inventory never goes negative. |
| Cost optimization | [Dev estimates](cost-optimization.md) isolate the fixed cost of idle infrastructure. | Reprice a bounded cloud test and reconcile its actual charges with the estimate before extending it. |
| Sustainability | [Local demo](../frontend/README.md) can be stopped between sessions. | Track idle task hours and utilization if a stack is launched. Remove unused capacity after testing. No emissions reduction has been measured. |

## Priorities before real transactions

1. Resolve security findings and test authentication, seller isolation and API abuse controls. Keep the local token issuer private.
2. Define an expiry and stock-release policy for unpaid orders. Integrate a real payment provider with authenticated callbacks and reconciliation. Demonstrate that duplicate callbacks cannot release inventory twice.
3. Agree on recovery time and data loss targets. Rehearse restoring both databases, identities and media, then verify checkout before switching traffic.

The simulator supports test decisions only. A successful local demo does not establish payment readiness, availability or recovery guarantees.

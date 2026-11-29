# Architecture decision records

[Project README](../../../README.md) · [AWS validation](../../../evidence/aws-validation-2026-11-28.md)

## 001 Commit the work order and history together

**Decision.** Lock the work order row while checking its expected version and the requested status transition. Update the row and insert the history event in the same PostgreSQL transaction. Return HTTP 409 when the supplied version is stale or the transition is invalid.

**Alternative and trade-off.** An asynchronous history writer would require durable event delivery, retries, and reconciliation before users could rely on a complete history. The transaction keeps both records consistent at commit. Edits to the same order serialize on one row, and callers must reload after a stale-version conflict.

**Evidence and review trigger.** Two concurrent assignments produced one success and one conflict. The completed order had four ordered history events. Measure lock contention if concurrent edits to the same order become frequent.

## 002 Use private EKS workers and an internal ALB

**Decision.** Run two API replicas on managed EKS workers across two Availability Zones. Use the AWS Load Balancer Controller and an internal ALB to route requests to ready pod IPs from inside the VPC.

**Alternative and trade-off.** ECS on Fargate would reduce Kubernetes operations for a small API. EKS supports the lab's objective of exercising Helm releases, Kubernetes readiness, and pod placement. The cluster, nodes, shared NAT gateway, and ALB add costs and operational work.

**Evidence and review trigger.** Both pod IPs were healthy ALB targets. Revisit the compute choice if a production team has a simpler container platform or limited Kubernetes support. External access requires an ingress and identity design.

## 003 Use private managed PostgreSQL

**Decision.** Use RDS PostgreSQL in private subnets for transactional writes and SQL percentile reports. Require TLS for database connections. The sandbox uses one Single-AZ instance and passes the RDS-managed credential through a Kubernetes Secret.

**Alternative and trade-off.** Self-managed PostgreSQL would require operating the database alongside the application. A Multi-AZ RDS deployment would improve the database availability design and increase lab cost. The Single-AZ profile keeps a lower idle footprint with one database failure domain.

**Evidence and review trigger.** The migration created both tables and seeded three work orders. The application read, wrote, and aggregated the data through EKS. Revisit database availability and recovery once the business sets recovery objectives. Replace the shared master credential with dedicated migration and runtime permissions before production.

## 004 Deploy by digest and roll back on failed readiness

**Decision.** Deploy the ECR artifact by digest in Helm. Gate the rollout on readiness and use Helm 4 rollback on failure to restore the last healthy application revision when readiness fails.

**Alternative and trade-off.** Deploying by tag makes the artifact less explicit in the deployment manifest. Rebuilding for promotion can introduce differences between test and production. Digest pinning supports promoting the same artifact. Helm rollback changes the application release, and migrations still need a schema compatibility and recovery plan.

**Evidence and review trigger.** The bad readiness path returned HTTP 404, and Helm restored the healthy release in 93.7 seconds. All eight sampled ALB requests succeeded. Require separate production approval and rehearse schema changes before adopting the promotion workflow.

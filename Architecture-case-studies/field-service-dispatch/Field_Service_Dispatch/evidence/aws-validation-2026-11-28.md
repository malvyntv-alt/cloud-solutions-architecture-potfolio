# AWS validation on November 28, 2026

The Field Service Dispatch lab ran in `us-east-2` with synthetic work orders.

| Check | Observed result |
| --- | --- |
| Infrastructure | Terraform validation passed. The reviewed recovery plan created one RDS PostgreSQL instance and preserved the existing EKS cluster and ECR repository. |
| Deployment | Two EKS workers were ready across two Availability Zones. Helm deployed two ready API replicas with zero restarts using the ECR image digest below. |
| Database migration | The migration job completed and created two tables with three seed rows. A retry created the missing Kubernetes Secret before the job could start. |
| End-to-end smoke test | Health, readiness and work-order reads returned HTTP 200. Concurrent assignments at version 0 returned HTTP 200 and 409. An invalid transition returned 409. The job completed with four history entries, and the report filters passed. |
| Internal ALB | Both targets became healthy on port 8080. Requests from inside the VPC returned HTTP 200 for readiness, the work-order history and the filtered completion report. |
| Rollout recovery | A test pod failed readiness with HTTP 404 on `/broken`. Helm marked revision 3 failed and restored revision 2 as revision 4 in 93.7 seconds. All eight sampled ALB readiness requests returned HTTP 200. Both replicas were ready after rollback, and work order 1 remained completed at version 4 with all four history entries. |
| Managed node maintenance | The AMI update drill was skipped. The node group's AMI release, `1.35.9-20261119`, matched the AWS recommended release at verification. |
| Teardown | Completed after validation. Terraform destroyed 28 resources and state was empty. Separate AWS checks confirmed removal of the EKS cluster and workers, ECR repository, RDS database and managed secret, internal ALB and target group, VPC, NAT gateway, Elastic IP, worker volumes, CloudWatch log group, and controller IAM resources. No RDS snapshots or automated backups remained. |

**Deployed image digest** `sha256:8b964fa62461ad0820f6a4d884f209baab67999d712fd6fd8477d1016520cf27`

The readiness requests sampled the rollback window. The run did not measure production availability or establish an availability SLA.

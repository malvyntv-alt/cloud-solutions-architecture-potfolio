# Field-Service Telemetry Ingestion

A Terraform and Python portfolio project that simulates field devices. A Cognito-authenticated client sends events over HTTPS to API Gateway. API Gateway enqueues directly to SQS and maps a successful enqueue to HTTP 202. A Python Lambda worker validates events and writes them to DynamoDB. A conditional write deduplicates retries with the same technician and event IDs. Failed messages retry individually and eventually move to the dead-letter queue.

This is the ingestion milestone. The EventBridge ticketing workflow and S3 archive are future milestones. The demo API has a 50 RPS steady throttle and 100-request burst setting. The 1,000 RPS design target requires separate load testing and configuration. Cognito authenticates demo clients, and technician IDs are synthetic client-provided data. For a real deployment, derive technician identity from trusted claims.

## Terraform layout

The root `main.tf` wires the modules together. Each module folder and its Terraform files share a number. For example, `modules/1_cognito/` contains `1_cognito.tf`, `1_variables.tf`, and `1_outputs.tf`. The numbers show a reading order. Terraform uses the dependencies in the root `main.tf` to determine creation order and can create independent resources in parallel.

| Module | Resources |
| --- | --- |
| `modules/1_cognito` | User pool and app client |
| `modules/2_queue` | SQS ingestion queue and dead-letter queue |
| `modules/3_database` | DynamoDB events table |
| `modules/4_api` | HTTP API, JWT authorizer, and SQS integration |
| `modules/5_worker` | Lambda, IAM, and SQS event source mapping. Python source is in `src/`. |
| `modules/6_monitoring` | CloudWatch dead-letter queue alarm |

Existing users of the flat starter should keep their Terraform state and review the plan before applying. The root `moved.tf` maps the earlier resource addresses to the modules.

## Deploy to an AWS sandbox

Authenticate the AWS CLI and install Terraform and Python 3. Run these commands from the repository root.

```sh
terraform init
terraform plan -out=demo.tfplan
terraform apply demo.tfplan
```

Use the Cognito console in the Terraform region (us-east-1 by default) to create a demo user in the pool shown by `terraform output -raw pool_id`. Obtain an ID token using the app client shown by `terraform output -raw client_id`. A newly created user with a temporary password must first complete the password-change challenge, or an administrator can set a permanent demo password.

```sh
export TELEMETRY_TOKEN="$(aws cognito-idp initiate-auth --region us-east-1 \
  --client-id "$(terraform output -raw client_id)" \
  --auth-flow USER_PASSWORD_AUTH \
  --auth-parameters USERNAME=demo,PASSWORD="$DEMO_PASSWORD" \
  --query AuthenticationResult.IdToken --output text)"
python3 simulate.py "$(terraform output -raw events_url)" --count 10 > baseline.jsonl
python3 simulate.py "$(terraform output -raw events_url)" --count 100 --workers 10 > burst.jsonl
python3 simulate.py "$(terraform output -raw events_url)" --count 2 --duplicate > duplicates.jsonl
unset TELEMETRY_TOKEN DEMO_PASSWORD
```

Set DEMO_PASSWORD privately before running the token command. Use throwaway demo credentials. If you change the region, use the same region in the AWS CLI and console.

## Verify

1. Check the simulator JSONL for HTTP 202 and record the accepted event IDs. A 202 means SQS accepted the event, and persistence happens asynchronously.
2. Use the DynamoDB console to look up each accepted event by technician ID and event ID. The duplicate run should produce one item with that run's event ID.
3. Review API Gateway latency, SQS oldest message age and queue depth in CloudWatch. If the burst never develops a backlog, record that result.
4. Submit an authenticated JSON event missing a required field and verify it appears in the dead-letter queue after repeated receives. The DLQ alarm can be viewed in CloudWatch.

AWS resources can incur charges. Run `terraform destroy` when finished with the sandbox demo. Keep Terraform state local and out of Git. GitHub Actions validates the source without AWS credentials. AWS deployment is manual.

## Publish to GitHub

From this directory, initialize Git, commit the files, and create a repository. Choose the visibility appropriate for your portfolio.

```sh
git init -b main
git add .
git commit -m "Build serverless telemetry ingestion demo"
gh auth login
gh repo create field-service-telemetry --private --source=. --push
```

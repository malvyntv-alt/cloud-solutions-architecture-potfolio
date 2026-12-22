# Portfolio walkthrough

## Demo 1 — normal operation

Calculate a quote, save, open Saved quotes, Event pipeline, and Notification inbox. Explain inputs, integer cents, pricing version, expiry and commit-before-email. “ACCEPTED” means the email provider accepted the request, not that the customer read or received it.

## Demo 2 — SQS outage

Enable SQS unavailable in the LOCAL failure lab. Create another quote. Show saved quote exists and outbox pending. Publication attempts increase and carry a simulated error category. Disable the fault and show recovery.

Discuss: exponential backoff, database capacity for backlog, oldest-event alarm, and why a DLQ cannot help a message that never reached SQS.

## Demo 3 — lost acknowledgment

Enable Publish acknowledgment lost. Save another quote. The simulator enqueues the message but reports failure to the publisher. The publisher retries the SAME event ID. Local inbox dedupes. State clearly that real SES can still send twice if it accepts a send just before a worker crashes.

## Demo 4 — email failure

Enable Email unavailable. Save a quote. Publication can succeed while notification processing remains pending. Restore email and observe recovery. The local adapter does not emulate real queue visibility or DLQ movement; demonstrate those in AWS after deployment.

## Evidence to collect after deploying

Date/time, Git commit/image tag, Terraform profile, region, database class, task counts, quote count and data size, average/peak RPS, p95/p99, error rate, outbox age, queue age, recovery start/end, last committed quote and recovered quote.

Publish screenshots and measured results in your own README. Never publish credentials, tokens, real customer data or raw Terraform state.

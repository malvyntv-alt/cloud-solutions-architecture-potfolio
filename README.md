# Cloud Solutions Architecture Portfolio

Six AWS case studies explore how reliability, security and cost influence service selection. Open a project for its architecture, a decision record for the alternatives, or the evidence for what was tested.

## Projects

| Project | Design question | Decision records | Evidence and limits |
| --- | --- | --- | --- |
| [Grove E-commerce Marketplace](Architecture-case-studies/aws-ecommerce-marketplace/README.md) | How can two buyers compete for the last item safely? | [Checkout transactions and event delivery](Architecture-case-studies/aws-ecommerce-marketplace/docs/decisions/README.md) | [Local tests and AWS gaps](Architecture-case-studies/aws-ecommerce-marketplace/README.md#evidence-and-boundaries) |
| [Auto-Financing Quotes Platform](Architecture-case-studies/auto-financing-quotes-platform/README.md) | How can a saved quote survive a notification outage? | [Transactional outbox and worker isolation](Architecture-case-studies/auto-financing-quotes-platform/docs/architecture/decisions/README.md) | [Live quote to email, later torn down](Architecture-case-studies/auto-financing-quotes-platform/docs/evidence/dated-exercises/2026-10-29-live-verification/README.md) |
| [Amplify Portfolio Hosting](Architecture-case-studies/amplify-portfolio-hosting/README.md) | How much infrastructure does a public site need? | [Managed hosting and anonymous analytics](Architecture-case-studies/amplify-portfolio-hosting/docs/architecture/decisions/README.md) | [Live deployment checks](Architecture-case-studies/amplify-portfolio-hosting/docs/evidence/2026-10-30-live-deployment/README.md) |
| [EnterpriseIQ AI Knowledge Assistant](Architecture-case-studies/enterpriseiq-gen-ai/README.md) | How should a knowledge assistant retrieve internal documents? | [Retrieval, identity and runtime](Architecture-case-studies/enterpriseiq-gen-ai/docs/portfolio/adr/README.md) | [Dev validation](Architecture-case-studies/enterpriseiq-gen-ai/docs/portfolio/evidence/README.md) |
| [Enterprise Hybrid Network](Architecture-case-studies/enterprise-hybrid-network/README.md) | How can routing isolate four network zones? | [Transit Gateway versus peering](Architecture-case-studies/enterprise-hybrid-network/docs/portfolio/decisions.md) | [Live lab torn down, failover unresolved](Architecture-case-studies/enterprise-hybrid-network/docs/live-validation-2026-11-06.md) |
| [Field Service Dispatch](Architecture-case-studies/field-service-dispatch/Field_Service_Dispatch/README.md) | How can a failed service release be reversed? | [Private EKS and rollback](Architecture-case-studies/field-service-dispatch/Field_Service_Dispatch/docs/architecture/decisions/README.md) | [AWS lab and Helm rollback](Architecture-case-studies/field-service-dispatch/Field_Service_Dispatch/evidence/aws-validation-2026-11-28.md) |

## Explore

[Case study index](Architecture-case-studies/README.md) / [Repository guide](docs/portfolio-structure.md) / [Contributing](CONTRIBUTING.md) / [Security](SECURITY.md)

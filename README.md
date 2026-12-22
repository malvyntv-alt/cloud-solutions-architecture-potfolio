# Cloud Solutions Architecture Portfolio

AWS architecture projects demonstrating infrastructure as code, application reliability, security boundaries and operational tradeoffs.

## Projects

| Project | Focus | Evidence |
|---|---|---|
| [Grove E-commerce Marketplace](Architecture-case-studies/aws-ecommerce-marketplace/README.md) | React, FastAPI, Terraform, ECS Fargate, Aurora PostgreSQL and DynamoDB | [Local validation and limitations](Architecture-case-studies/aws-ecommerce-marketplace/README.md#evidence-and-boundaries) |
| [Auto-Financing Quotes Platform](Architecture-case-studies/auto-financing-quotes-platform/README.md) | Terraform, ECS Fargate, Aurora PostgreSQL, Cognito, transactional outbox, SQS, Lambda and SES | [Live quote-to-email verification](Architecture-case-studies/auto-financing-quotes-platform/docs/evidence/dated-exercises/2026-10-29-live-verification/README.md) |
| [Amplify Portfolio Hosting](Architecture-case-studies/amplify-portfolio-hosting/README.md) | Amplify, API Gateway, Lambda, DynamoDB, IAM and modular Terraform | [Deployed: live verification](Architecture-case-studies/amplify-portfolio-hosting/docs/evidence/2026-10-30-live-deployment/README.md) |
| [EnterpriseIQ AI Knowledge Assistant](Architecture-case-studies/enterpriseiq-gen-ai/README.md) | Bedrock RAG, S3 Vectors, Nova Lite, Cognito, API Gateway, Lambda, React and Terraform | [DEV evidence and validation](Architecture-case-studies/enterpriseiq-gen-ai/docs/portfolio/evidence/README.md) |
| [Enterprise Hybrid Network](Architecture-case-studies/enterprise-hybrid-network/README.md) | VPC segmentation, Transit Gateway, IPsec/BGP VPN, hybrid DNS, SSM and Terraform | [Live validation and verified teardown](Architecture-case-studies/enterprise-hybrid-network/docs/live-validation-2026-11-06.md); failover recovery remains unfinished |

The Auto-Financing live exercise verified signed-in quote saving, sequential retry behavior and email receipt on the existing standalone AWS deployment, followed by verified regional teardown. Moving code into this portfolio does not create a second stack. Failure/recovery and performance remain unmeasured; the record states those limits.

## Explore

- [Architecture case studies](Architecture-case-studies/README.md): project index and contribution layout.
- [Portfolio structure and validation](docs/portfolio-structure.md): ownership, workflow paths and adding projects.
- [Contributing](CONTRIBUTING.md) and [security](SECURITY.md).

## Repository structure

```text
cloud-solutions-architecture-portfolio/
|-- README.md
|-- Architecture-case-studies/
|   |-- README.md
|   |-- auto-financing-quotes-platform/
|   |-- aws-ecommerce-marketplace/
|   |-- amplify-portfolio-hosting/
|   |-- enterpriseiq-gen-ai/
|   `-- enterprise-hybrid-network/
|-- .github/workflows/
|-- scripts/
`-- docs/
```

Projects are ordinary folders in one Git repository. They do not contain nested .git directories or submodules. Future projects should be siblings of auto-financing-quotes-platform inside Architecture-case-studies/.

## Start the application locally

From this portfolio root, with Python 3.12+:

```powershell
Set-Location Architecture-case-studies/auto-financing-quotes-platform
python -m app.server
```

Open http://127.0.0.1:8080. Local queue, identity and email inbox are simulations. See the project README for tests, deployment and limits.

## Validation and deployment

Run `python scripts/verify-portfolio.py` from the portfolio root for link and public-artifact checks. Application and Terraform commands run from the relevant project folder.

Root workflows validate the imported project. Image publishing is manual and requires this portfolio repository's OIDC trust and GitHub variables. No workflow creates or destroys AWS infrastructure.

This portfolio was assembled locally without copying deployment credentials, state, private tfvars, provider caches or raw logs.

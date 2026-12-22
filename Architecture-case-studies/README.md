# Architecture Case Studies

[Portfolio home](../README.md)

Projects below contain implementation and supporting architecture documentation. Read each project's evidence and limitations before treating a capability as deployed or measured.

| Project | What to explore |
|---|---|
| [Grove E-commerce Marketplace](aws-ecommerce-marketplace/README.md) | Six FastAPI services, concurrent checkout, simulated payments and [AWS cost analysis](aws-ecommerce-marketplace/docs/cost-optimization.md) |
| [Auto-Financing Quotes Platform](auto-financing-quotes-platform/README.md) | Reliable quote persistence, asynchronous notifications, Terraform, authentication and operational tradeoffs |
| [Amplify Portfolio Hosting](amplify-portfolio-hosting/README.md) | Public hosting, anonymous page views, six Terraform modules; deployed at [malvernvito.com](https://malvernvito.com/) |
| [EnterpriseIQ AI Knowledge Assistant](enterpriseiq-gen-ai/README.md) | Authenticated serverless RAG with Bedrock, S3 Vectors and Nova Lite; [case study and trade-offs](enterpriseiq-gen-ai/docs/portfolio/README.md), [evidence](enterpriseiq-gen-ai/docs/portfolio/evidence/README.md) |
| [Enterprise Hybrid Network](enterprise-hybrid-network/README.md) | Four-zone TGW segmentation, simulated strongSwan/FRR data center, VPN/BGP and hybrid DNS; [live evidence](enterprise-hybrid-network/docs/live-validation-2026-11-06.md), verified teardown and unresolved failover recovery |
| [Field Service Dispatch Modernization](field-service-dispatch/Field_Service_Dispatch/README.md) | Digest-pinned API on EKS, RDS PostgreSQL, internal ALB, concurrency testing, and verified Helm rollback |

## Add another project

Create a sibling directory with a clear lowercase-hyphenated name. Include a README covering the problem, your ownership, architecture, decisions, implementation, validation and remaining work.

Example structure:

```text
your-project/
├── README.md
├── docs/
│   ├── architecture/
│   └── evidence/
├── infra/
└── tests/
```

Include only folders that the implementation actually needs. Register the project in both indexes and add root CI checks. Do not copy nested Git metadata or invent deployment evidence.

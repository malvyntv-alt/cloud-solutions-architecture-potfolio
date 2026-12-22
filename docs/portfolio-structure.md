# Portfolio ownership and layout

[Portfolio home](../README.md) / [Case studies](../Architecture-case-studies/README.md)

Each project lives in an ordinary folder under `Architecture-case-studies/`. Run application and Terraform commands from the directory specified in the project README. GitHub Actions workflows run from the portfolio's [root workflow directory](../.github/workflows/).

## Validation

Run `python scripts/verify-portfolio.py` from the portfolio root to check links, layout and tracked file boundaries. Configure repository-specific OIDC trust and environment variables before publishing images.

## Auto-Financing local example

From this portfolio root, with Python 3.12+:

```powershell
Set-Location Architecture-case-studies/auto-financing-quotes-platform
python -m app.server
```

Open http://127.0.0.1:8080. Local queue, identity and email inbox are simulations. See the project README for tests, deployment and limits.

## Adding projects

Add a sibling folder under Architecture-case-studies, document status/ownership/decisions/evidence, update both indexes and CI, then run link/artifact checks. Keep project files local to the project and shared portfolio policy at the root.

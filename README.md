# gcp-security

[![terraform](https://github.com/andrewblooman/gcp-security/actions/workflows/terraform.yml/badge.svg)](https://github.com/andrewblooman/gcp-security/actions/workflows/terraform.yml)
[![Google Cloud](https://img.shields.io/badge/Google_Cloud-security-4285F4?logo=googlecloud&logoColor=white)](https://cloud.google.com/security)
[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.9-844FBA?logo=terraform&logoColor=white)](https://developer.hashicorp.com/terraform)
[![Google provider](https://img.shields.io/badge/hashicorp%2Fgoogle-~%3E%207.0-844FBA?logo=terraform&logoColor=white)](https://registry.terraform.io/providers/hashicorp/google/latest)
[![Snyk IaC](https://img.shields.io/badge/scanned_with-Snyk_IaC-4C4A73?logo=snyk&logoColor=white)](https://docs.snyk.io/scan-with-snyk/snyk-iac)
[![Status: not production tested](https://img.shields.io/badge/status-not_production_tested-orange)](#status)

A monorepo of **security-focused projects for Google Cloud**: controls you deploy to harden a GCP estate, written as Terraform and YAML. Each project turns a security design (often from an accompanying article) into infrastructure as code that you can deploy, test in a non-production project, and reuse across environments.

## Projects

| Project | What it secures | Key GCP services |
| --- | --- | --- |
| [container-remediation-pipeline](container-remediation-pipeline/) | Critical, fixable container CVEs: Trivy scans images, and Claude Code opens a minimal fix PR for a human to review | Cloud Build, Cloud Run jobs, Artifact Registry, Secret Manager, Cloud Scheduler |
| [network-egress-controls](network-egress-controls/) | Outbound traffic: allow-listed domains per workload, plus blocks on restricted countries and known bad destinations | Secure Web Proxy (next hop), policy-based routes, Cloud NGFW (network + hierarchical), Cloud DNS, Cloud Logging |

## Project layout

Every project is self-contained and follows the same shape:

```
<project>/
  README.md       # design, deploy order, limits
  modules/        # reusable modules: no provider or backend config
  envs/
    dev/          # root module: backend, provider, tfvars -> modules
    prod/         # add when needed: copy dev, change labels and backend prefix
```

Each env has its own state, under the backend prefix `gcp-security/<project>/<env>`.

## Usage

```bash
cd <project>/envs/dev
cp backend.hcl.example backend.hcl            # state bucket + prefix
cp terraform.tfvars.example terraform.tfvars  # project values
terraform init -backend-config=backend.hcl
terraform plan -out=tfplan
terraform apply tfplan
```

`*.tfvars` and `backend.hcl` are git-ignored. Secrets never go into Terraform: secret values are added out of band, so they stay out of state.

## Security principles

- **Secure by default.** Modules hard-code the safe options (for example, uniform bucket-level access and public access prevention) rather than exposing them as switches.
- **Least privilege.** IAM is granted on the narrowest resource, to a dedicated service account per component.
- **Pinned inputs.** Container images are pinned by digest, and inputs are validated.
- **Fail closed.** Being restricted never depends on a tag or service account, only getting access does. Controls with a wide blast radius need an explicit input, and each project's README gives the rollout order.

## Status

These projects are reference implementations for a blog series on GCP security. CI runs `terraform fmt`, `terraform validate` on every env and a Snyk IaC scan on each pull request, but have not been applied end to end in a real project. Deploy them to a non-production project first.

# CLAUDE.md

A monorepo of security-focused GCP projects, written as Terraform and YAML. Each top-level folder is a self-contained project (see README.md).

## Commands

```bash
terraform fmt -recursive                    # from the repo root, before every commit
cd <project>/envs/dev && terraform init -backend=false && terraform validate
```

Validate every env you touch. Run a Snyk IaC scan (`snyk_iac_scan`) on any changed project, and fix new findings or say explicitly why one is accepted. If a project ever gains scripts, use `python3.14`.

CI (`.github/workflows/terraform.yml`) runs the same checks: `fmt`, `validate` on every `<project>/envs/<env>` (found automatically, using the committed lock file), and Snyk IaC failing on medium or above. Actions are pinned by commit SHA; keep them pinned.

## Layout rules

- `<project>/modules/<name>/`: reusable. Holds `main.tf`, `variables.tf`, `outputs.tf` and `versions.tf`. **No** provider blocks, backend or tfvars. Pin `hashicorp/google` as `>= 7.0, < 8.0`.
- `<project>/envs/<env>/`: thin roots. Each holds the `gcs` backend (partial config via `backend.hcl`), the provider with `default_labels` (`env`, `project`, `managed_by`), the `.terraform.lock.hcl` (committed), and `terraform.tfvars.example` and `backend.hcl.example`.
- Projects do not reference each other's modules. If a module is needed in two projects, ask before promoting it to a shared location.
- A new project gets a README and a row in the root README's project table.

## Security invariants (don't weaken)

- **No secret values in Terraform.** Create secret containers and IAM only. Values are added with `gcloud secrets versions add`.
- Never commit `*.tfvars`, `backend.hcl`, state, plans or PDFs.
- Images are pinned by digest, enforced by `validation` blocks. Never fill a digest you have not verified.
- Grant IAM on the narrowest resource with `*_iam_member` (additive). Avoid `*_iam_policy` / `*_iam_binding` unless the authoritative overwrite is the point.
- Buckets keep UBLA and public access prevention. VMs get no external IP. Firewall rules log.
- Controls fail closed by default: being restricted never depends on a tag or service account, only getting access does. Controls with a wide blast radius beyond the project (for example a folder-level policy) need an explicit input such as a folder ID, and each project README gives a safe rollout order.
- Mark anything not verified against real GCP behaviour (log filters, metric labels, API body shapes) as unverified in the project README.

## Conventions

- Comment the *why*, and the design step a resource implements, not what the HCL already says.
- `for_each` keys and `count` must be known at plan time. Key IAM grants by a stable caller-supplied name, and keep possibly-computed values (emails, members) in map values. Never `distinct()` a list before taking its length for `count`.
- Variables have a `description` and a type. Use `optional()` defaults and `validation` for inputs that can break security.
- Commits use Conventional Commits, scoped by project, for example `feat(network-egress-controls): ...`.

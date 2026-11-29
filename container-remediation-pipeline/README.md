# container-remediation-pipeline

Terraform for the [CVE remediation pipeline](https://github.com/andrewblooman/gcp-cloudbuild-ai-remediation): Trivy scans in Cloud Build, a Cloud Run job that opens a Linear ticket and a GitHub PR. It replaces the `gcloud` commands in that repo's README (deployment steps 2–5, 8, 11, 12 and the monitoring alert).

The application code, `Dockerfile`, `scan.yaml` and `rescan.yaml` stay in that repo. The Cloud Build triggers here point at it.

## Layout

```
modules/
  service-accounts/      # SAs + project-level roles
  gcs-bucket/            # UBLA + public access prevention always on; optional CMEK and access logs
  artifact-registry/     # repository + reader/writer IAM
  secret-manager/        # secret containers + accessor IAM (never values)
  cloud-run-job/         # digest-pinned Cloud Run job + job IAM
  remediation-pipeline/  # wires the modules above into the pipeline
envs/
  dev/                   # backend, provider, tfvars
```

## What it creates

| README step | Resources |
| --- | --- |
| 2 | Required APIs (`enable_apis`) |
| 3 | `apps` and `security` Artifact Registry repos, `gcr` topic (`create_gcr_topic`), report bucket with a 30-day delete rule |
| 4–5 | 5 service accounts, project / registry / bucket / act-as grants |
| 8 | 3 secret containers with accessor grants for `vuln-remediator`. **No values** |
| 11 | `vuln-remediator` job plus executor and viewer grants for `image-scanner` (only when `job_image` is set) |
| 12 | `scan-pushed-images`, `scan-image` and `rescan-running` triggers, `nightly-rescan` scheduler (only when `build_config_repo_uri` and `job_image` are set) |
| 14 | Alert policy on failed job executions |

Trigger substitutions set `_REGION`, `_ALLOWED_PREFIX`, `_BUCKET`, `_JOB`, `_SCAN_TRIGGER`, `_TRIVY_IMAGE` and `_SDK_IMAGE`. The substitution defaults in `scan.yaml` / `rescan.yaml` don't need editing per project.

## Deploy order

The job needs an image and populated secrets, and the triggers need a GitHub connection. So it takes two applies.

**Phase 1: foundations.** Leave `job_image` and `build_config_repo_uri` unset.

```bash
terraform apply
```

**Between phases (manual):**

1. Add the secret values. They never touch Terraform state:
   ```bash
   read -rsp 'Anthropic API key: ' K; echo; printf '%s' "$K" | gcloud secrets versions add anthropic-api-key --data-file=-
   read -rsp 'Linear API key: '    K; echo; printf '%s' "$K" | gcloud secrets versions add linear-api-key --data-file=-
   gcloud secrets versions add github-app-key --data-file=path/to/app.private-key.pem
   unset K
   ```
2. Build and push the job image (upstream README step 10) to the `job_image_repository` output, and note the digest.
3. Connect the remediation repo to Cloud Build (1st-gen Cloud Build GitHub App, in the console).

**Phase 2: job and triggers.** Set `job_image`, `build_config_repo_uri`, `trivy_image` and `sdk_image`, then `terraform apply` again. All three images must be pinned by digests you have verified. The build images are required because `scan.yaml` and `rescan.yaml` ship `REPLACE_WITH_VERIFIED_DIGEST` placeholders. Check the digests with `docker buildx imagetools inspect <image>`.

Still manual: the GitHub App and Linear setup (upstream steps 6–7), and labelling app images (step 13).

## Notes

- The Terraform identity needs Service Account User on `image-scanner` and `image-rescan` to create triggers that run as them (Owner has this).
- `secret_versions` pins versions (default `"1"`). Rotate by adding a version, then bumping it here.
- Restrict who can publish to the `gcr` topic: a forged message can start a scan. This module does not manage topic IAM authoritatively, because that could remove Artifact Registry's own publisher access.
- The scheduler calls the global, non-location `triggers/<id>:run` endpoint, whose body is `{"branchName": ...}`. The upstream README posts that body to the `locations/global` endpoint, which expects a different request shape.
- If app base images live in another registry, grant `vuln-remediator` `roles/artifactregistry.reader` there.

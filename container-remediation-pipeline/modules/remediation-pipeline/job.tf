# README step 11: the remediation job. Created once job_image is set.
module "job" {
  source = "../cloud-run-job"
  count  = var.job_image == null ? 0 : 1

  project_id            = var.project_id
  location              = var.region
  name                  = var.job_name
  image                 = var.job_image
  service_account_email = module.service_accounts.emails["vuln-remediator"]
  max_retries           = 0
  timeout               = var.job_timeout
  memory                = var.job_memory
  labels                = var.labels
  deletion_protection   = var.job_deletion_protection

  env = merge(var.job_extra_env, {
    REPORT_BUCKET      = module.report_bucket.name
    ALLOWED_PREFIX     = module.apps_registry.url
    GITHUB_ORG         = var.github_org
    GH_APP_ID          = var.github_app_id
    GH_INSTALLATION_ID = var.github_installation_id
    LINEAR_TEAM_ID     = var.linear_team_id
    REPO_ALLOWLIST     = join(",", var.repo_allowlist)
  })

  secret_env = {
    ANTHROPIC_API_KEY = { secret = module.secrets.ids["anthropic-api-key"], version = var.secret_versions.anthropic_api_key }
    LINEAR_API_KEY    = { secret = module.secrets.ids["linear-api-key"], version = var.secret_versions.linear_api_key }
    GH_APP_KEY        = { secret = module.secrets.ids["github-app-key"], version = var.secret_versions.github_app_key }
  }

  # scan.yaml starts this one job with per-run env overrides. Both roles are
  # needed: the executor role has no run.jobs.get, which `gcloud run jobs execute` calls first.
  iam_members = {
    scanner-execute = { role = "roles/run.jobsExecutorWithOverrides", member = local.sa["image-scanner"] }
    scanner-view    = { role = "roles/run.viewer", member = local.sa["image-scanner"] }
  }

  # Accessor grants must exist before the job revision tries to read the secrets
  depends_on = [module.secrets]
}

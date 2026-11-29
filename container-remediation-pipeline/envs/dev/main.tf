module "remediation_pipeline" {
  source = "../../modules/remediation-pipeline"

  project_id = var.project_id
  region     = var.region

  github_org             = var.github_org
  github_app_id          = var.github_app_id
  github_installation_id = var.github_installation_id
  linear_team_id         = var.linear_team_id
  repo_allowlist         = var.repo_allowlist

  secret_versions = var.secret_versions

  job_image               = var.job_image
  job_extra_env           = var.job_extra_env
  job_deletion_protection = false # dev: allow teardown

  build_config_repo_uri = var.build_config_repo_uri
  trivy_image           = var.trivy_image
  sdk_image             = var.sdk_image

  alert_notification_channels = var.alert_notification_channels
}

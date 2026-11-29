# README step 12: Cloud Build triggers and the nightly scheduler.
# Created once build_config_repo_uri is set and the job exists.
locals {
  triggers_enabled = var.build_config_repo_uri != null && var.job_image != null
  branch_ref       = "refs/heads/${var.build_config_branch}"
  gcr_topic        = var.create_gcr_topic ? google_pubsub_topic.gcr[0].id : "projects/${var.project_id}/topics/gcr"
  scan_trigger     = "scan-image"

  # Trigger substitutions override the defaults in scan.yaml / rescan.yaml, so
  # those files no longer need editing per project.
  sdk_override = var.sdk_image == null ? {} : { _SDK_IMAGE = var.sdk_image }

  scan_substitutions = merge(local.sdk_override, var.trivy_image == null ? {} : { _TRIVY_IMAGE = var.trivy_image }, {
    _REGION         = var.region
    _ALLOWED_PREFIX = module.apps_registry.url
    _BUCKET         = module.report_bucket.name
    _JOB            = var.job_name
  })

  rescan_substitutions = merge(local.sdk_override, {
    _REGION         = var.region
    _ALLOWED_PREFIX = module.apps_registry.url
    _SCAN_TRIGGER   = local.scan_trigger
  })
}

# Scan on push
resource "google_cloudbuild_trigger" "scan_pushed_images" {
  count = local.triggers_enabled ? 1 : 0

  project         = var.project_id
  location        = "global"
  name            = "scan-pushed-images"
  description     = "Trivy scan of each image pushed to ${module.apps_registry.url}"
  service_account = module.service_accounts.ids["image-scanner"]

  pubsub_config {
    topic = local.gcr_topic
  }

  source_to_build {
    uri       = var.build_config_repo_uri
    ref       = local.branch_ref
    repo_type = "GITHUB"
  }

  git_file_source {
    path      = "scan.yaml"
    uri       = var.build_config_repo_uri
    revision  = local.branch_ref
    repo_type = "GITHUB"
  }

  substitutions = merge(local.scan_substitutions, {
    _IMAGE_REF = "$(body.message.data.digest)"
    _ACTION    = "$(body.message.data.action)"
    _TAG       = "$(body.message.data.tag)"
  })

  filter = "_ACTION == \"INSERT\" && _TAG != \"\""
}

# Same file, run on demand by the rescan
resource "google_cloudbuild_trigger" "scan_image" {
  count = local.triggers_enabled ? 1 : 0

  project         = var.project_id
  location        = "global"
  name            = local.scan_trigger
  description     = "Trivy scan of one digest, started by rescan-running"
  service_account = module.service_accounts.ids["image-scanner"]

  source_to_build {
    uri       = var.build_config_repo_uri
    ref       = local.branch_ref
    repo_type = "GITHUB"
  }

  git_file_source {
    path      = "scan.yaml"
    uri       = var.build_config_repo_uri
    revision  = local.branch_ref
    repo_type = "GITHUB"
  }

  substitutions = local.scan_substitutions
}

# Nightly rescan of what Cloud Run is serving
resource "google_cloudbuild_trigger" "rescan_running" {
  count = local.triggers_enabled ? 1 : 0

  project         = var.project_id
  location        = "global"
  name            = "rescan-running"
  description     = "Find digests Cloud Run is serving and scan each one"
  service_account = module.service_accounts.ids["image-rescan"]

  source_to_build {
    uri       = var.build_config_repo_uri
    ref       = local.branch_ref
    repo_type = "GITHUB"
  }

  git_file_source {
    path      = "rescan.yaml"
    uri       = var.build_config_repo_uri
    revision  = local.branch_ref
    repo_type = "GITHUB"
  }

  substitutions = local.rescan_substitutions
}

resource "google_cloud_scheduler_job" "nightly_rescan" {
  count = local.triggers_enabled ? 1 : 0

  project   = var.project_id
  region    = var.region
  name      = "nightly-rescan"
  schedule  = var.rescan_schedule
  time_zone = var.rescan_time_zone

  http_target {
    http_method = "POST"
    # Global trigger, non-location endpoint: its request body is a RepoSource.
    uri  = "https://cloudbuild.googleapis.com/v1/projects/${var.project_id}/triggers/${google_cloudbuild_trigger.rescan_running[0].trigger_id}:run"
    body = base64encode(jsonencode({ branchName = var.build_config_branch }))

    headers = {
      "Content-Type" = "application/json"
    }

    oauth_token {
      service_account_email = module.service_accounts.emails["rescan-scheduler"]
      scope                 = "https://www.googleapis.com/auth/cloud-platform"
    }
  }
}

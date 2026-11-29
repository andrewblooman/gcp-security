output "service_accounts" {
  description = "Service account emails, keyed by account ID."
  value       = module.service_accounts.emails
}

output "apps_registry" {
  description = "Registry path app builds push to. Matches the job's ALLOWED_PREFIX."
  value       = module.apps_registry.url
}

output "job_image_repository" {
  description = "Where to push the remediation job image."
  value       = "${module.security_registry.url}${var.job_name}"
}

output "report_bucket" {
  description = "Trivy report bucket."
  value       = module.report_bucket.name
}

output "secret_ids" {
  description = "Secrets to populate with `gcloud secrets versions add`."
  value       = module.secrets.ids
}

output "job_name" {
  description = "Cloud Run job name, or null until job_image is set."
  value       = one(module.job[*].name)
}

output "trigger_ids" {
  description = "Cloud Build trigger IDs, empty until build_config_repo_uri and job_image are set."
  value = local.triggers_enabled ? {
    scan_pushed_images = google_cloudbuild_trigger.scan_pushed_images[0].trigger_id
    scan_image         = google_cloudbuild_trigger.scan_image[0].trigger_id
    rescan_running     = google_cloudbuild_trigger.rescan_running[0].trigger_id
  } : {}
}

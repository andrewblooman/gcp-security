output "service_accounts" {
  value = module.remediation_pipeline.service_accounts
}

output "apps_registry" {
  value = module.remediation_pipeline.apps_registry
}

output "job_image_repository" {
  value = module.remediation_pipeline.job_image_repository
}

output "report_bucket" {
  value = module.remediation_pipeline.report_bucket
}

output "secret_ids" {
  value = module.remediation_pipeline.secret_ids
}

output "job_name" {
  value = module.remediation_pipeline.job_name
}

output "trigger_ids" {
  value = module.remediation_pipeline.trigger_ids
}

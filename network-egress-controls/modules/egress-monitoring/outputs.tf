output "alert_policy_ids" {
  description = "Deny alert policy IDs."
  value = {
    firewall_deny = google_monitoring_alert_policy.firewall_deny.id
    proxy_deny    = google_monitoring_alert_policy.proxy_deny.id
  }
}

output "log_bucket" {
  description = "Egress log bucket ID."
  value       = google_logging_project_bucket_config.egress.id
}

output "siem_topic" {
  description = "Pub/Sub topic for the SIEM to subscribe to, or null."
  value       = one(google_pubsub_topic.siem[*].id)
}

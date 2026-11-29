output "alert_policy_ids" {
  description = "Deny alert policy IDs."
  value = {
    firewall_deny = google_monitoring_alert_policy.firewall_deny.id
    proxy_deny    = google_monitoring_alert_policy.proxy_deny.id
  }
}

output "policy_name" {
  description = "Firewall policy name, for adding environment-specific rules (keep priorities clear of 100-499 and 10000)."
  value       = google_compute_network_firewall_policy.this.name
}

output "policy_id" {
  description = "Firewall policy ID."
  value       = google_compute_network_firewall_policy.this.id
}

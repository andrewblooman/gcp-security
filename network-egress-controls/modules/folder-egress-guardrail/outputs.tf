output "policy_id" {
  description = "Hierarchical firewall policy ID."
  value       = google_compute_firewall_policy.this.id
}

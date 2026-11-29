output "network_id" {
  value = module.vpc.network_id
}

output "proxy_address" {
  value = module.swp.address
}

output "proxied_source_ranges" {
  description = "Every VM in these ranges egresses through the proxy."
  value       = module.swp.proxied_source_ranges
}

output "firewall_policy" {
  value = module.egress_firewall.policy_name
}

output "test_vms" {
  value = var.create_test_vm ? {
    app_sa = "gcloud compute ssh egress-test --tunnel-through-iap --zone ${var.region}-a --project ${var.project_id}"
    no_sa  = "gcloud compute ssh egress-test-nosa --tunnel-through-iap --zone ${var.region}-a --project ${var.project_id}"
  } : null
}

output "log_bucket" {
  value = module.monitoring.log_bucket
}

output "siem_topic" {
  value = module.monitoring.siem_topic
}

output "network_id" {
  value = module.vpc.network_id
}

output "proxy_address" {
  value = module.swp.address
}

output "route_tag" {
  description = "Tag that puts a workload on the proxy route, or null when every VM uses it."
  value       = module.swp.route_tag
}

output "nonweb_route_tag" {
  description = "Tag for non-web workloads on the non-web subnet (skips the proxy), or null."
  value       = module.vpc.nonweb_route_tag
}

output "firewall_policy" {
  value = module.egress_firewall.policy_name
}

output "test_vm" {
  value = var.create_test_vm ? "gcloud compute ssh egress-test --tunnel-through-iap --zone ${var.region}-a --project ${var.project_id}" : null
}

output "log_bucket" {
  value = module.monitoring.log_bucket
}

output "siem_topic" {
  value = module.monitoring.siem_topic
}

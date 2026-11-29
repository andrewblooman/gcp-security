output "network_id" {
  value = module.vpc.network_id
}

output "proxy_address" {
  value = module.swp.address
}

output "route_tag" {
  description = "Tag workloads with this to send their web traffic through the proxy."
  value       = module.swp.route_tag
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

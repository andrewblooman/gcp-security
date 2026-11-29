output "gateway_id" {
  description = "Gateway ID."
  value       = google_network_services_gateway.this.id
}

output "address" {
  description = "Gateway address (the proxy route's next hop)."
  value       = var.address
}

output "route_tag" {
  description = "Network tag that puts a workload on the proxy route, or null when the route applies to every VM."
  value       = var.route_tag
}

output "service_accounts" {
  description = "Every service account with an allow rule (may repeat). Feed these to the egress firewall's web rule. Not deduplicated here: distinct() over computed emails makes the list length unknown at plan time."
  value       = flatten([for r in values(var.allow_rules) : r.service_accounts])
}

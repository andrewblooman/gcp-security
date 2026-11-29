output "network_id" {
  description = "VPC ID (projects/<p>/global/networks/<name>)."
  value       = google_compute_network.this.id
}

output "network_name" {
  description = "VPC name."
  value       = google_compute_network.this.name
}

output "workload_subnet_id" {
  description = "Workload subnet ID."
  value       = google_compute_subnetwork.workloads.id
}

output "workload_subnet_cidr" {
  description = "Workload subnet range."
  value       = google_compute_subnetwork.workloads.ip_cidr_range
}

output "proxy_only_subnet_id" {
  description = "Proxy-only subnet ID. The gateway must be created after it."
  value       = google_compute_subnetwork.proxy_only.id
}

output "nonweb_subnet_id" {
  description = "Non-web subnet ID, or null."
  value       = one(google_compute_subnetwork.nonweb[*].id)
}

output "nonweb_route_tag" {
  description = "Tag for non-web workloads (skips the proxy), or null when there is no non-web subnet."
  value       = var.nonweb_subnet_cidr == null ? null : var.nonweb_route_tag
}

variable "project_id" {
  description = "Project that owns the network."
  type        = string
}

variable "region" {
  description = "Region for the subnets. The next hop proxy only serves its own region."
  type        = string
}

variable "name" {
  description = "VPC name."
  type        = string
}

variable "workload_subnet_cidr" {
  description = "Range for workloads that egress through the proxy. The proxy's own address is taken from this range."
  type        = string
}

variable "proxy_only_subnet_cidr" {
  description = "Proxy-only subnet (REGIONAL_MANAGED_PROXY) required by Secure Web Proxy. /23 recommended."
  type        = string
}

variable "nonweb_subnet_cidr" {
  description = "Optional subnet with its own Cloud NAT for non-web egress (SFTP and similar). null skips it."
  type        = string
  default     = null
}

variable "nonweb_route_tag" {
  description = "Network tag for non-web workloads. Their 0.0.0.0/0 traffic skips the proxy and leaves through the non-web subnet's NAT. On any other subnet the tag reaches nothing: no NAT, no external IP."
  type        = string
  default     = "nonweb-egress"
}

variable "nonweb_route_priority" {
  description = "Priority of the non-web bypass route. Must be lower (more preferred) than the proxy route's priority (900 by default)."
  type        = number
  default     = 800
}

variable "private_google_access_dns" {
  description = "Resolve *.googleapis.com to private.googleapis.com (199.36.153.8/30) so Google API traffic skips the proxy."
  type        = bool
  default     = true
}

variable "flow_log_sampling" {
  description = "VPC flow log sampling rate for the subnets (0 to 1)."
  type        = number
  default     = 0.5
}

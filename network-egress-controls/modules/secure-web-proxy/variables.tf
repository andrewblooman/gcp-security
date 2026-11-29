variable "project_id" {
  description = "Project that owns the proxy."
  type        = string
}

variable "region" {
  description = "Proxy region. A next hop proxy only serves workloads in its own region."
  type        = string
}

variable "name" {
  description = "Name for the gateway and its security policy."
  type        = string
  default     = "egress"
}

variable "network_id" {
  description = "VPC the proxy serves. One next hop proxy per VPC per region."
  type        = string
}

variable "subnetwork_id" {
  description = "Subnet the gateway address is taken from (the workload subnet)."
  type        = string
}

variable "address" {
  description = "Internal IPv4 address for the gateway, inside subnetwork_id. The proxy route points at it."
  type        = string
}

variable "ports" {
  description = "Ports the gateway listens on."
  type        = list(number)
  default     = [80, 443]
}

variable "proxied_source_ranges" {
  description = <<-EOT
    Subnet ranges whose internet traffic is forced through the proxy by policy-based
    routes. No tags and no service accounts: every VM in these ranges is covered,
    including one an attacker creates. Only list subnets in the proxy's region.
  EOT
  type        = list(string)

  validation {
    condition     = length(var.proxied_source_ranges) > 0
    error_message = "List at least one proxied source range (the workload subnet)."
  }
}

variable "bypass_dest_ranges" {
  description = "Destinations from the proxied ranges that keep normal routing instead of the proxy: internal ranges and private.googleapis.com."
  type        = list(string)
  default     = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "199.36.153.8/30"]
}

variable "route_priority" {
  description = "Policy-based route priority for the proxy route. Lower numbers win."
  type        = number
  default     = 200
}

variable "bypass_priority" {
  description = "Policy-based route priority for the bypass routes. Must be lower than route_priority so it wins."
  type        = number
  default     = 100

  validation {
    condition     = var.bypass_priority < var.route_priority
    error_message = "bypass_priority must be lower (win over) route_priority."
  }
}

variable "allow_rules" {
  description = <<-EOT
    Per-application allow lists, keyed by name. Each becomes a URL list plus a rule
    that only matches the given service accounts. Anything not matched is denied.
    Quote wildcard domains ("*.example.com"). Priorities must be unique.
  EOT
  type = map(object({
    priority         = number
    service_accounts = list(string)
    domains          = list(string)
    description      = optional(string)
  }))

  validation {
    condition     = length(distinct([for r in values(var.allow_rules) : r.priority])) == length(var.allow_rules)
    error_message = "Each allow rule needs a unique priority."
  }

  validation {
    condition     = alltrue([for r in values(var.allow_rules) : length(r.service_accounts) > 0 && length(r.domains) > 0])
    error_message = "Each allow rule needs at least one service account and one domain. One app's list should never become everyone's."
  }

  validation {
    condition     = alltrue(flatten([for r in values(var.allow_rules) : [for d in r.domains : !strcontains(d, "/")]]))
    error_message = "Domains are host names only (no scheme or path). Path filtering needs TLS inspection."
  }
}

variable "certificate_urls" {
  description = "Certificate Manager certificates. Only needed for TLS inspection."
  type        = list(string)
  default     = []
}

variable "labels" {
  description = "Labels for the gateway."
  type        = map(string)
  default     = {}
}

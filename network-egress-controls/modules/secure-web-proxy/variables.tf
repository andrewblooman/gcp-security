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

variable "route_tag" {
  description = <<-EOT
    Which VMs the proxy route applies to. Required, so the caller chooses explicitly:
      null      every VM in the VPC (the target design: internet access always goes via the proxy)
      "<tag>"   only VMs with this network tag. Use it to migrate an existing VPC one app at
                a time, then switch to null.
    Routes can't be scoped to a subnet, only to tags. The non-web path opts out with its
    own, more preferred route (see the vpc module).
  EOT
  type        = string
}

variable "route_priority" {
  description = "Proxy route priority. Must beat (be lower than) the default internet route, 1000."
  type        = number
  default     = 900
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

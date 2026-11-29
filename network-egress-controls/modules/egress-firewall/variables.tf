variable "project_id" {
  description = "Project that owns the policy."
  type        = string
}

variable "name" {
  description = "Global network firewall policy name."
  type        = string
  default     = "egress"
}

variable "network_id" {
  description = "VPC to attach the policy to."
  type        = string
}

variable "threat_intelligence_lists" {
  description = "Google Threat Intelligence lists to deny, one rule each from priority 100 (10 apart). Append new lists at the end so existing rules keep their priority."
  type        = list(string)
  default = [
    "iplist-known-malicious-ips",
    "iplist-tor-exit-nodes",
    "iplist-anon-proxies",
    "iplist-crypto-miners", # common post-compromise payload
    "iplist-vpn-providers", # tunnelling out via commercial VPNs; check for legitimate use first
  ]

  validation {
    condition     = length(var.threat_intelligence_lists) <= 10
    error_message = "At most 10 lists: priorities 100-190 sit below the country rule at 200."
  }
}

variable "denied_region_codes" {
  description = "ISO 3166 country codes to deny (priority 200). Defaults cover UK (OFSI) sanctions on Russia and Belarus plus common high-risk jurisdictions. Agree yours with legal and compliance. Empty skips the rule."
  type        = list(string)
  default     = ["BY", "CN", "CU", "IR", "KP", "RU"]
}

variable "internal_ranges" {
  description = "Internal destinations allowed on all protocols (priority 300)."
  type        = list(string)
  default     = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
}

variable "allow_private_google_apis" {
  description = "Allow tcp:443 to private.googleapis.com, 199.36.153.8/30 (priority 310)."
  type        = bool
  default     = true
}

variable "web_service_accounts" {
  description = "Service accounts allowed tcp:80/443 to anywhere (priority 400). Only safe for workloads on the proxy route, where SWP makes the final decision."
  type        = list(string)
  default     = []
}

variable "fqdn_allows" {
  description = <<-EOT
    Non-web egress for workloads OFF the proxy route (own subnet + NAT), keyed by name.
    FQDN objects have no wildcards and map at most 32 IPv4 addresses per name.
    Priorities must be 500-9999: after the threat and country denies, before the final deny.
  EOT
  type = map(object({
    priority         = number
    service_accounts = list(string)
    fqdns            = list(string)
    protocol         = optional(string, "tcp")
    ports            = list(string)
  }))
  default = {}

  validation {
    condition     = alltrue([for r in values(var.fqdn_allows) : r.priority >= 500 && r.priority <= 9999])
    error_message = "fqdn_allows priorities must be between 500 and 9999."
  }

  validation {
    condition     = alltrue(flatten([for r in values(var.fqdn_allows) : [for f in r.fqdns : !strcontains(f, "*")]]))
    error_message = "FQDN objects do not support wildcards."
  }

  validation {
    condition     = alltrue([for r in values(var.fqdn_allows) : length(r.service_accounts) > 0])
    error_message = "Each FQDN allow must target at least one service account."
  }

  # An empty list would widen the rule: no ports means every port, no FQDNs means any destination.
  validation {
    condition     = alltrue([for r in values(var.fqdn_allows) : length(r.ports) > 0 && length(r.fqdns) > 0])
    error_message = "Each FQDN allow needs at least one port and one FQDN."
  }

  validation {
    condition     = alltrue([for r in values(var.fqdn_allows) : contains(["tcp", "udp"], r.protocol)])
    error_message = "protocol must be tcp or udp."
  }
}

variable "final_deny" {
  description = "Deny all other egress (priority 10000). Opt-in: enable once allow lists are built from discovery, or immediately on a new, empty VPC."
  type        = bool
  default     = false
}

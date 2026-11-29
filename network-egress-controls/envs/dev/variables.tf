variable "project_id" {
  type = string
}

variable "region" {
  type    = string
  default = "europe-west2"
}

variable "network_name" {
  type    = string
  default = "egress-vpc"
}

variable "workload_subnet_cidr" {
  type    = string
  default = "10.10.0.0/24"
}

variable "proxy_only_subnet_cidr" {
  type    = string
  default = "10.129.0.0/23"
}

variable "nonweb_subnet_cidr" {
  description = "Subnet with Cloud NAT for non-web egress. null skips it."
  type        = string
  default     = null
}

variable "swp_route_tag" {
  description = "null (default here, because dev builds its own empty VPC) routes every VM through the proxy. Set a tag only to migrate a VPC with existing workloads one app at a time."
  type        = string
  default     = null
}

variable "swp_apps" {
  description = "Per-app domain allow lists for the proxy: name => { priority, service_accounts, domains }."
  type = map(object({
    priority         = number
    service_accounts = list(string)
    domains          = list(string)
    description      = optional(string)
  }))
  default = {}
}

variable "fqdn_allows" {
  description = "Non-web egress allows for workloads in the non-web subnet. See modules/egress-firewall."
  type = map(object({
    priority         = number
    service_accounts = list(string)
    fqdns            = list(string)
    protocol         = optional(string, "tcp")
    ports            = list(string)
  }))
  default = {}
}

variable "denied_region_codes" {
  type    = list(string)
  default = ["BY", "CN", "CU", "IR", "KP", "RU", "XC", "XD"]
}

variable "final_deny" {
  description = "Deny all other egress. On by default in dev only because dev builds its own empty VPC; set false while discovering traffic on a VPC with existing workloads."
  type        = bool
  default     = true
}

variable "create_test_vm" {
  description = "Create a small VM on the proxy route, reachable over IAP SSH, to test the controls."
  type        = bool
  default     = true
}

variable "test_vm_domains" {
  description = "Domains the test VM may reach through the proxy."
  type        = list(string)
  default     = ["api.github.com"]
}

variable "notification_channels" {
  type    = list(string)
  default = []
}

variable "log_retention_days" {
  description = "Retention for the egress log bucket."
  type        = number
  default     = 365
}

variable "lock_log_bucket" {
  description = "Lock log retention. Irreversible; leave false in dev."
  type        = bool
  default     = false
}

variable "siem_export" {
  description = "Export egress logs to Pub/Sub for a SIEM."
  type        = bool
  default     = false
}

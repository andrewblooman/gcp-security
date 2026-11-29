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
  description = "Deny all other egress, so the VPC fails closed. Set false only while discovering traffic on a VPC with existing workloads."
  type        = bool
  default     = true
}

variable "guardrail_folder_id" {
  description = "Numeric folder ID for the hierarchical egress guardrail (no internet from any other VPC in the folder). null skips it. Cuts off every other VPC in the folder: use a non-production folder first."
  type        = string
  default     = null
}

variable "create_test_vm" {
  description = "Create two small VMs on the workload subnet, reachable over IAP SSH: one with an allow-listed service account, one with no service account."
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

variable "test_vm_external_ip" {
  description = "Give both test VMs an external IP, to prove an external IP doesn't bypass the controls. Test only; blocked anyway if compute.vmExternalIpAccess is enforced."
  type        = bool
  default     = false
}

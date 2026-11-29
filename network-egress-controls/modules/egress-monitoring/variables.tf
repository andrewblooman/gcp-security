variable "project_id" {
  description = "Project to monitor."
  type        = string
}

variable "name" {
  description = "Prefix for the DNS policy and alert names."
  type        = string
  default     = "egress"
}

variable "network_id" {
  description = "VPC to enable DNS query logging on. A network can only have one DNS server policy."
  type        = string
}

variable "dns_query_logging" {
  description = "Log DNS queries: a cheap way to find what workloads talk to before enforcing, and to spot DNS tunnelling."
  type        = bool
  default     = true
}

variable "notification_channels" {
  description = "Notification channel IDs for the deny alerts."
  type        = list(string)
  default     = []
}

variable "alert_rate_limit" {
  description = "Minimum time between notifications from each deny alert."
  type        = string
  default     = "300s"
}

variable "region" {
  description = "Location for the egress log bucket and SIEM topic, for example europe-west2 (keeps logs in the UK)."
  type        = string
}

variable "log_retention_days" {
  description = "How long the egress log bucket keeps firewall, proxy, DNS, NAT and flow logs. The _Default bucket only keeps 30 days."
  type        = number
  default     = 365

  validation {
    condition     = var.log_retention_days >= 1 && var.log_retention_days <= 3650
    error_message = "log_retention_days must be between 1 and 3650."
  }
}

variable "lock_log_bucket" {
  description = "Lock the log bucket's retention so logs can't be deleted early. IRREVERSIBLE: the retention can never be reduced and the bucket can't be deleted while it holds logs."
  type        = bool
  default     = false
}

variable "siem_export" {
  description = "Also export egress logs to a Pub/Sub topic for a SIEM to subscribe to."
  type        = bool
  default     = false
}

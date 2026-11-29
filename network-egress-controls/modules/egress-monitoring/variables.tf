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

variable "folder_id" {
  description = "Folder (numeric ID) the guardrail is attached to. Every VPC in every project under it is covered."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.folder_id))
    error_message = "folder_id is the numeric folder ID, without the folders/ prefix."
  }
}

variable "name" {
  description = "Short name for the hierarchical firewall policy."
  type        = string
  default     = "egress-guardrail"
}

variable "approved_networks" {
  description = "Self links of the VPCs whose egress is handed down to their own controls (proxy routing + network firewall policy). All other VPCs in the folder get no internet egress."
  type        = list(string)

  validation {
    condition     = length(var.approved_networks) > 0
    error_message = "List at least one approved VPC, or every VPC in the folder loses internet egress."
  }
}

variable "internal_ranges" {
  description = "Destinations every VPC may still reach (handed down with goto_next): internal ranges and private.googleapis.com."
  type        = list(string)
  default     = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "199.36.153.8/30"]
}

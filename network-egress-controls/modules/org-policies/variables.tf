variable "parent" {
  description = "Where to set the policies: organizations/<id>, folders/<id> or projects/<id>. Test on a non-production folder or project first."
  type        = string

  validation {
    condition     = can(regex("^(organizations|folders|projects)/[a-z0-9-]+$", var.parent))
    error_message = "parent must be organizations/<id>, folders/<id> or projects/<id>."
  }
}

variable "deny_vm_external_ip" {
  description = "compute.vmExternalIpAccess: no VM can have an external IP."
  type        = bool
  default     = true
}

variable "require_run_all_traffic_egress" {
  description = "run.allowedVPCEgress: new Cloud Run revisions must send all traffic through the VPC."
  type        = bool
  default     = true
}

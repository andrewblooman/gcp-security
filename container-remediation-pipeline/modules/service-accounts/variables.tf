variable "project_id" {
  description = "Project that owns the service accounts."
  type        = string
}

variable "accounts" {
  description = "Service accounts to create, keyed by account ID. project_roles are granted on the project with no condition."
  type = map(object({
    display_name  = optional(string)
    description   = optional(string, "Managed by Terraform")
    project_roles = optional(set(string), [])
  }))
}

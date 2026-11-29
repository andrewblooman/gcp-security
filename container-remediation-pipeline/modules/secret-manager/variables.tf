variable "project_id" {
  description = "Project that owns the secrets."
  type        = string
}

variable "secrets" {
  description = "Secrets to create, keyed by secret ID. accessors (stable key => member) get roles/secretmanager.secretAccessor on that secret only."
  type = map(object({
    accessors = optional(map(string), {})
    labels    = optional(map(string), {})
  }))
}

variable "project_id" {
  description = "Project that owns the job."
  type        = string
}

variable "location" {
  description = "Job region."
  type        = string
}

variable "name" {
  description = "Job name."
  type        = string
}

variable "image" {
  description = "Container image, pinned by digest (<repo>@sha256:<64 hex>)."
  type        = string

  validation {
    condition     = can(regex("@sha256:[a-f0-9]{64}$", var.image))
    error_message = "image must be pinned by digest: <repository>@sha256:<64 hex characters>."
  }
}

variable "service_account_email" {
  description = "Service account the job runs as."
  type        = string
}

variable "max_retries" {
  description = "Retries per failed task."
  type        = number
  default     = 0
}

variable "timeout" {
  description = "Task timeout, as a duration in seconds, for example 1800s."
  type        = string
  default     = "1800s"
}

variable "cpu" {
  description = "CPU limit."
  type        = string
  default     = "1"
}

variable "memory" {
  description = "Memory limit. Cloud Run job storage is in memory, so size for the largest workload."
  type        = string
  default     = "512Mi"
}

variable "env" {
  description = "Plain environment variables."
  type        = map(string)
  default     = {}
}

variable "secret_env" {
  description = "Environment variables sourced from Secret Manager: name => { secret, version }. Pin versions rather than using latest."
  type = map(object({
    secret  = string
    version = string
  }))
  default = {}
}

variable "iam_members" {
  description = "Additive job IAM grants, as stable key => { role, member }. Keys must be known at plan time; members may be computed."
  type = map(object({
    role   = string
    member = string
  }))
  default = {}
}

variable "labels" {
  description = "Labels for the job."
  type        = map(string)
  default     = {}
}

variable "deletion_protection" {
  description = "Block terraform destroy of the job."
  type        = bool
  default     = true
}

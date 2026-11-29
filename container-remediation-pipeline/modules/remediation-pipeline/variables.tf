# ---- Project ----------------------------------------------------------------

variable "project_id" {
  description = "Project to deploy into. Ideally a dedicated security project: the permission to create builds is project-wide."
  type        = string
}

variable "region" {
  description = "Region for the registries, bucket, job and scheduler."
  type        = string
}

variable "enable_apis" {
  description = "Enable the required APIs. Turn off if APIs are managed elsewhere."
  type        = bool
  default     = true
}

variable "labels" {
  description = "Labels applied to resources that support them."
  type        = map(string)
  default     = {}
}

# ---- Registries, topic, reports ---------------------------------------------

variable "apps_repository_id" {
  description = "Artifact Registry repository holding the app images to scan."
  type        = string
  default     = "apps"
}

variable "security_repository_id" {
  description = "Artifact Registry repository holding the remediation job image."
  type        = string
  default     = "security"
}

variable "create_gcr_topic" {
  description = "Create the gcr Pub/Sub topic. Artifact Registry only publishes to a topic with this exact name; set false if it already exists."
  type        = bool
  default     = true
}

variable "report_bucket_name" {
  description = "Trivy report bucket. Defaults to <project_id>-trivy-reports."
  type        = string
  default     = null
}

variable "report_retention_days" {
  description = "Reports double as locks, so this is how often an unfixed finding is raised again."
  type        = number
  default     = 30
}

# ---- Remediation job --------------------------------------------------------

variable "job_name" {
  description = "Cloud Run job name."
  type        = string
  default     = "vuln-remediator"
}

variable "job_image" {
  description = "Remediation job image pinned by digest. Leave null on the first apply: the job (and everything that depends on it) is created once the image is built and pushed."
  type        = string
  default     = null

  validation {
    condition     = var.job_image == null || can(regex("@sha256:[a-f0-9]{64}$", var.job_image))
    error_message = "job_image must be pinned by digest: <repository>@sha256:<64 hex characters>."
  }
}

variable "job_memory" {
  description = "Job memory. Storage is in memory, so size for the largest repository."
  type        = string
  default     = "2Gi"
}

variable "job_timeout" {
  description = "Job task timeout."
  type        = string
  default     = "1800s"
}

variable "job_deletion_protection" {
  description = "Block terraform destroy of the job."
  type        = bool
  default     = true
}

variable "github_org" {
  description = "GitHub org that the image_source label must point to."
  type        = string
}

variable "github_app_id" {
  description = "GitHub App ID."
  type        = string
}

variable "github_installation_id" {
  description = "GitHub App installation ID."
  type        = string
}

variable "linear_team_id" {
  description = "Linear team for tickets."
  type        = string
}

variable "repo_allowlist" {
  description = "Repository names allowed for remediation. Empty allows any repo in github_org."
  type        = list(string)
  default     = []
}

variable "job_extra_env" {
  description = "Optional job settings, for example CLAUDE_MAX_TURNS, CLAUDE_MAX_BUDGET_USD, DUE_DAYS, NPM_REGISTRY."
  type        = map(string)
  default     = {}
}

variable "secret_versions" {
  description = "Pinned Secret Manager versions the job reads."
  type = object({
    anthropic_api_key = optional(string, "1")
    linear_api_key    = optional(string, "1")
    github_app_key    = optional(string, "1")
  })
  default = {}
}

# ---- Cloud Build triggers and scheduler -------------------------------------

variable "build_config_repo_uri" {
  description = "GitHub repo holding scan.yaml and rescan.yaml, for example https://github.com/my-org/gcp-cloudbuild-ai-remediation. It must already be connected to Cloud Build (1st gen GitHub App connection). null skips the triggers and scheduler."
  type        = string
  default     = null

  # scan.yaml / rescan.yaml ship REPLACE_WITH_VERIFIED_DIGEST placeholders, so
  # builds can't pull their images unless verified digests are supplied here.
  validation {
    condition     = var.build_config_repo_uri == null || (var.trivy_image != null && var.sdk_image != null)
    error_message = "Setting build_config_repo_uri requires trivy_image and sdk_image (verified, digest-pinned)."
  }
}

variable "build_config_branch" {
  description = "Branch the triggers build from."
  type        = string
  default     = "main"
}

variable "trivy_image" {
  description = "_TRIVY_IMAGE for scan.yaml, pinned by a digest you have verified. Required when build_config_repo_uri is set."
  type        = string
  default     = null

  validation {
    condition     = var.trivy_image == null || can(regex("@sha256:[a-f0-9]{64}$", var.trivy_image))
    error_message = "trivy_image must be pinned by digest."
  }
}

variable "sdk_image" {
  description = "_SDK_IMAGE for scan.yaml and rescan.yaml, pinned by a digest you have verified. Required when build_config_repo_uri is set."
  type        = string
  default     = null

  validation {
    condition     = var.sdk_image == null || can(regex("@sha256:[a-f0-9]{64}$", var.sdk_image))
    error_message = "sdk_image must be pinned by digest."
  }
}

variable "rescan_schedule" {
  description = "Cron schedule for the nightly rescan."
  type        = string
  default     = "0 6 * * *"
}

variable "rescan_time_zone" {
  description = "Time zone for rescan_schedule."
  type        = string
  default     = "Europe/London"
}

# ---- Monitoring -------------------------------------------------------------

variable "alert_notification_channels" {
  description = "Notification channel IDs for the failed-execution alert."
  type        = list(string)
  default     = []
}

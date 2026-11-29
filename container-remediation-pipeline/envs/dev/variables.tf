variable "project_id" {
  type = string
}

variable "region" {
  type    = string
  default = "europe-west2"
}

variable "github_org" {
  type = string
}

variable "github_app_id" {
  type = string
}

variable "github_installation_id" {
  type = string
}

variable "linear_team_id" {
  type = string
}

variable "repo_allowlist" {
  type    = list(string)
  default = []
}

variable "job_image" {
  description = "Leave null on the first apply; set to <repo>@sha256:<digest> once the image is pushed."
  type        = string
  default     = null
}

variable "job_extra_env" {
  type    = map(string)
  default = {}
}

variable "build_config_repo_uri" {
  description = "Repo with scan.yaml / rescan.yaml, connected to Cloud Build. null skips triggers."
  type        = string
  default     = null
}

variable "trivy_image" {
  type    = string
  default = null
}

variable "sdk_image" {
  type    = string
  default = null
}

variable "alert_notification_channels" {
  type    = list(string)
  default = []
}

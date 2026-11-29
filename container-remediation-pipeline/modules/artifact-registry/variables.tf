variable "project_id" {
  description = "Project that owns the repository."
  type        = string
}

variable "location" {
  description = "Repository location, for example europe-west2."
  type        = string
}

variable "repository_id" {
  description = "Repository ID."
  type        = string
}

variable "description" {
  description = "Repository description."
  type        = string
  default     = null
}

variable "format" {
  description = "Repository format."
  type        = string
  default     = "DOCKER"
}

variable "labels" {
  description = "Labels for the repository."
  type        = map(string)
  default     = {}
}

variable "readers" {
  description = "Members granted roles/artifactregistry.reader, as stable key => member. Keys must be known at plan time; members may be computed."
  type        = map(string)
  default     = {}
}

variable "writers" {
  description = "Members granted roles/artifactregistry.writer, as stable key => member. Keys must be known at plan time; members may be computed."
  type        = map(string)
  default     = {}
}

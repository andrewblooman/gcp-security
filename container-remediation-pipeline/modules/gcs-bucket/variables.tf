variable "project_id" {
  description = "Project that owns the bucket."
  type        = string
}

variable "name" {
  description = "Globally unique bucket name."
  type        = string
}

variable "location" {
  description = "Bucket location, for example europe-west2."
  type        = string
}

variable "delete_after_days" {
  description = "Delete objects this many days after creation. null keeps objects forever."
  type        = number
  default     = null
}

variable "versioning" {
  description = "Enable object versioning."
  type        = bool
  default     = false
}

variable "force_destroy" {
  description = "Allow terraform destroy to delete a bucket that still holds objects."
  type        = bool
  default     = false
}

variable "labels" {
  description = "Labels for the bucket."
  type        = map(string)
  default     = {}
}

variable "iam_members" {
  description = "Additive bucket IAM grants, as stable key => { role, member }. Keys must be known at plan time; members may be computed."
  type = map(object({
    role   = string
    member = string
  }))
  default = {}
}

variable "kms_key_name" {
  description = "Cloud KMS key for default object encryption (CMEK). null uses Google-managed keys. The GCS service agent needs encrypter/decrypter on the key."
  type        = string
  default     = null
}

variable "access_log_bucket" {
  description = "Bucket that receives usage and storage access logs. null disables access logging (Cloud Audit Logs still apply)."
  type        = string
  default     = null
}

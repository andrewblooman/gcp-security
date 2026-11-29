# Secure defaults: uniform bucket-level access and public access prevention are
# always on and cannot be turned off through this module.
resource "google_storage_bucket" "this" {
  project       = var.project_id
  name          = var.name
  location      = var.location
  force_destroy = var.force_destroy
  labels        = var.labels

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = var.versioning
  }

  dynamic "encryption" {
    for_each = var.kms_key_name == null ? [] : [var.kms_key_name]
    content {
      default_kms_key_name = encryption.value
    }
  }

  dynamic "logging" {
    for_each = var.access_log_bucket == null ? [] : [var.access_log_bucket]
    content {
      log_bucket        = logging.value
      log_object_prefix = var.name
    }
  }

  dynamic "lifecycle_rule" {
    for_each = var.delete_after_days == null ? [] : [var.delete_after_days]
    content {
      action {
        type = "Delete"
      }
      condition {
        age = lifecycle_rule.value
      }
    }
  }
}

locals {
  iam = merge([
    for role, members in var.iam_members : {
      for member in members : "${role} ${member}" => { role = role, member = member }
    }
  ]...)
}

resource "google_storage_bucket_iam_member" "this" {
  for_each = local.iam

  bucket = google_storage_bucket.this.name
  role   = each.value.role
  member = each.value.member
}

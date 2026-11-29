# Creates the secret containers and access grants only. Secret VALUES are never
# managed here, so they never land in Terraform state. Add them out of band:
#   printf '%s' "$VALUE" | gcloud secrets versions add <id> --data-file=-
resource "google_secret_manager_secret" "this" {
  for_each = var.secrets

  project   = var.project_id
  secret_id = each.key
  labels    = each.value.labels

  replication {
    auto {}
  }
}

locals {
  iam = merge([
    for id, secret in var.secrets : {
      for key, member in secret.accessors : "${id} ${key}" => { id = id, member = member }
    }
  ]...)
}

resource "google_secret_manager_secret_iam_member" "accessor" {
  for_each = local.iam

  project   = var.project_id
  secret_id = google_secret_manager_secret.this[each.value.id].secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = each.value.member
}

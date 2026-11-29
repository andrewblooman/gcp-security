resource "google_artifact_registry_repository" "this" {
  project       = var.project_id
  location      = var.location
  repository_id = var.repository_id
  description   = var.description
  format        = var.format
  labels        = var.labels
}

locals {
  iam = merge(
    { for m in var.readers : "roles/artifactregistry.reader ${m}" => { role = "roles/artifactregistry.reader", member = m } },
    { for m in var.writers : "roles/artifactregistry.writer ${m}" => { role = "roles/artifactregistry.writer", member = m } },
  )
}

resource "google_artifact_registry_repository_iam_member" "this" {
  for_each = local.iam

  project    = var.project_id
  location   = var.location
  repository = google_artifact_registry_repository.this.name
  role       = each.value.role
  member     = each.value.member
}

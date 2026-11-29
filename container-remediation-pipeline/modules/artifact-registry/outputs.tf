output "id" {
  description = "Repository resource ID."
  value       = google_artifact_registry_repository.this.id
}

output "url" {
  description = "Docker registry path for the repository, with a trailing slash (<location>-docker.pkg.dev/<project>/<repo>/)."
  value       = "${var.location}-docker.pkg.dev/${var.project_id}/${var.repository_id}/"
}

output "ids" {
  description = "Secret IDs, keyed by the input key."
  value       = { for k, s in google_secret_manager_secret.this : k => s.secret_id }
}

output "names" {
  description = "Full secret resource names (projects/<number>/secrets/<id>)."
  value       = { for k, s in google_secret_manager_secret.this : k => s.name }
}

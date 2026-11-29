resource "google_cloud_run_v2_job" "this" {
  project             = var.project_id
  location            = var.location
  name                = var.name
  labels              = var.labels
  deletion_protection = var.deletion_protection

  template {
    task_count = 1

    template {
      service_account = var.service_account_email
      max_retries     = var.max_retries
      timeout         = var.timeout

      containers {
        image = var.image

        resources {
          limits = {
            cpu    = var.cpu
            memory = var.memory
          }
        }

        dynamic "env" {
          for_each = var.env
          content {
            name  = env.key
            value = env.value
          }
        }

        dynamic "env" {
          for_each = var.secret_env
          content {
            name = env.key
            value_source {
              secret_key_ref {
                secret  = env.value.secret
                version = env.value.version
              }
            }
          }
        }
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

resource "google_cloud_run_v2_job_iam_member" "this" {
  for_each = local.iam

  project  = var.project_id
  location = var.location
  name     = google_cloud_run_v2_job.this.name
  role     = each.value.role
  member   = each.value.member
}

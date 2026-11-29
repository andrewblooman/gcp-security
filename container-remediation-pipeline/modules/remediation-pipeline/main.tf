locals {
  report_bucket_name = coalesce(var.report_bucket_name, "${var.project_id}-trivy-reports")

  apis = [
    "artifactregistry.googleapis.com",
    "cloudbuild.googleapis.com",
    "run.googleapis.com",
    "pubsub.googleapis.com",
    "storage.googleapis.com",
    "secretmanager.googleapis.com",
    "cloudscheduler.googleapis.com",
    "iam.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
  ]

  sa = module.service_accounts.members
}

# README step 2: enable APIs
resource "google_project_service" "this" {
  for_each = var.enable_apis ? toset(local.apis) : toset([])

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

# README steps 4 and 5 (project-level grants): service accounts
module "service_accounts" {
  source     = "../service-accounts"
  project_id = var.project_id

  accounts = {
    app-build = {
      description   = "Application image builds"
      project_roles = ["roles/logging.logWriter"]
    }
    image-scanner = {
      description   = "scan.yaml: Trivy scan and start remediation"
      project_roles = ["roles/logging.logWriter"]
    }
    image-rescan = {
      description = "rescan.yaml: find running digests and start scans"
      project_roles = [
        "roles/logging.logWriter",
        "roles/run.viewer",
        "roles/cloudbuild.builds.editor",
      ]
    }
    rescan-scheduler = {
      description   = "Cloud Scheduler: start the nightly rescan"
      project_roles = ["roles/cloudbuild.builds.editor"]
    }
    vuln-remediator = {
      description = "Cloud Run job: ticket, remediate, PR"
    }
  }

  depends_on = [google_project_service.this]
}

# image-rescan runs scan builds as image-scanner; the scheduler runs rescan as image-rescan
resource "google_service_account_iam_member" "rescan_acts_as_scanner" {
  service_account_id = module.service_accounts.ids["image-scanner"]
  role               = "roles/iam.serviceAccountUser"
  member             = local.sa["image-rescan"]
}

resource "google_service_account_iam_member" "scheduler_acts_as_rescan" {
  service_account_id = module.service_accounts.ids["image-rescan"]
  role               = "roles/iam.serviceAccountUser"
  member             = local.sa["rescan-scheduler"]
}

# README step 3: registries, topic and report bucket
module "apps_registry" {
  source        = "../artifact-registry"
  project_id    = var.project_id
  location      = var.region
  repository_id = var.apps_repository_id
  description   = "Application images, scanned on push and nightly"
  labels        = var.labels

  writers = { app-build = local.sa["app-build"] }
  readers = {
    image-scanner   = local.sa["image-scanner"]
    vuln-remediator = local.sa["vuln-remediator"]
  }

  depends_on = [google_project_service.this]
}

module "security_registry" {
  source        = "../artifact-registry"
  project_id    = var.project_id
  location      = var.region
  repository_id = var.security_repository_id
  description   = "Security tooling images (remediation job)"
  labels        = var.labels

  depends_on = [google_project_service.this]
}

# Artifact Registry publishes push events to a topic that must be called gcr.
# Anyone who can publish here can start a scan, so keep publisher access tight.
resource "google_pubsub_topic" "gcr" {
  count = var.create_gcr_topic ? 1 : 0

  project = var.project_id
  name    = "gcr"
  labels  = var.labels

  depends_on = [google_project_service.this]
}

module "report_bucket" {
  source            = "../gcs-bucket"
  project_id        = var.project_id
  name              = local.report_bucket_name
  location          = var.region
  delete_after_days = var.report_retention_days
  labels            = var.labels

  # The scanner creates and reads reports (create-if-absent is the lock); the job only reads
  iam_members = {
    scanner-create = { role = "roles/storage.objectCreator", member = local.sa["image-scanner"] }
    scanner-read   = { role = "roles/storage.objectViewer", member = local.sa["image-scanner"] }
    job-read       = { role = "roles/storage.objectViewer", member = local.sa["vuln-remediator"] }
  }

  depends_on = [google_project_service.this]
}

# README step 8: secret containers. Values are added out of band, never in state.
module "secrets" {
  source     = "../secret-manager"
  project_id = var.project_id

  secrets = {
    anthropic-api-key = { accessors = { vuln-remediator = local.sa["vuln-remediator"] }, labels = var.labels }
    linear-api-key    = { accessors = { vuln-remediator = local.sa["vuln-remediator"] }, labels = var.labels }
    github-app-key    = { accessors = { vuln-remediator = local.sa["vuln-remediator"] }, labels = var.labels }
  }

  depends_on = [google_project_service.this]
}

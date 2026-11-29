# README step 14: alert on failed job executions. Failures before the ticket
# exists only show up in logs, so this is the main signal that the job is broken.
resource "google_monitoring_alert_policy" "job_failed" {
  count = var.job_image == null ? 0 : 1

  project      = var.project_id
  display_name = "${var.job_name}: failed execution"
  combiner     = "OR"
  user_labels  = var.labels

  notification_channels = var.alert_notification_channels

  conditions {
    display_name = "Failed ${var.job_name} execution"

    condition_threshold {
      filter          = "resource.type = \"cloud_run_job\" AND resource.labels.job_name = \"${var.job_name}\" AND metric.type = \"run.googleapis.com/job/completed_execution_count\" AND metric.labels.result = \"failed\""
      comparison      = "COMPARISON_GT"
      threshold_value = 0
      duration        = "0s"

      aggregations {
        alignment_period   = "300s"
        per_series_aligner = "ALIGN_SUM"
      }
    }
  }

  documentation {
    mime_type = "text/markdown"
    content   = "The ${var.job_name} Cloud Run job failed. Check its logs: `resource.type=\"cloud_run_job\" AND resource.labels.job_name=\"${var.job_name}\"`."
  }

  depends_on = [google_project_service.this]
}

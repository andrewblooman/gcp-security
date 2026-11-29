# Step 4 of the design: log, and alert on denies. Once allow lists are stable, a
# workload suddenly trying an unknown destination is worth investigating.

resource "google_dns_policy" "logging" {
  count = var.dns_query_logging ? 1 : 0

  project        = var.project_id
  name           = "${var.name}-dns-logging"
  description    = "Log DNS queries for egress discovery and tunnelling detection"
  enable_logging = true

  networks {
    network_url = var.network_id
  }
}

resource "google_monitoring_alert_policy" "firewall_deny" {
  project      = var.project_id
  display_name = "${var.name}: egress denied by firewall"
  combiner     = "OR"

  notification_channels = var.notification_channels

  conditions {
    display_name = "Firewall policy denied egress"
    condition_matched_log {
      filter = <<-EOT
        log_id("compute.googleapis.com/firewall")
        jsonPayload.disposition="DENIED"
        jsonPayload.rule_details.direction="EGRESS"
      EOT
    }
  }

  alert_strategy {
    notification_rate_limit {
      period = var.alert_rate_limit
    }
    auto_close = "1800s"
  }

  documentation {
    mime_type = "text/markdown"
    content   = "A workload tried to reach a blocked destination (threat list, restricted country, or not allowed). Check `jsonPayload.connection` and `jsonPayload.instance` in the firewall log."
  }
}

resource "google_monitoring_alert_policy" "proxy_deny" {
  project      = var.project_id
  display_name = "${var.name}: request refused by Secure Web Proxy"
  combiner     = "OR"

  notification_channels = var.notification_channels

  conditions {
    display_name = "Secure Web Proxy refused a request"
    condition_matched_log {
      # Match the proxy's policy decision: an allowed destination can return its own 403
      filter = <<-EOT
        resource.type="networkservices.googleapis.com/Gateway"
        jsonPayload.enforcedGatewaySecurityPolicy.matchedRules.action="DENIED"
      EOT
    }
  }

  alert_strategy {
    notification_rate_limit {
      period = var.alert_rate_limit
    }
    auto_close = "1800s"
  }

  documentation {
    mime_type = "text/markdown"
    content   = "A workload requested a domain that is not on its allow list. Add it (with an owner and a reason) or investigate."
  }
}

# ---- Retention: egress logs in their own bucket, kept for log_retention_days --
# Logs still reach _Default (30 days) too; this bucket is the long-term record.

locals {
  egress_log_filter = <<-EOT
    log_id("compute.googleapis.com/firewall")
    OR log_id("compute.googleapis.com/vpc_flows")
    OR log_id("compute.googleapis.com/nat_flows")
    OR log_id("dns.googleapis.com/dns_queries")
    OR resource.type="networkservices.googleapis.com/Gateway"
  EOT
}

resource "google_logging_project_bucket_config" "egress" {
  project        = var.project_id
  location       = var.region
  bucket_id      = "${var.name}-logs"
  description    = "Egress control logs: firewall, Secure Web Proxy, DNS, NAT and VPC flows"
  retention_days = var.log_retention_days
  locked         = var.lock_log_bucket
}

# Same-project log bucket destination: no extra IAM needed for the writer identity
resource "google_logging_project_sink" "egress" {
  project                = var.project_id
  name                   = "${var.name}-logs"
  description            = "Route egress control logs to the ${var.name}-logs bucket"
  destination            = "logging.googleapis.com/${google_logging_project_bucket_config.egress.id}"
  filter                 = local.egress_log_filter
  unique_writer_identity = true
}

# ---- Optional SIEM export via Pub/Sub -----------------------------------------

resource "google_pubsub_topic" "siem" {
  count = var.siem_export ? 1 : 0

  project = var.project_id
  name    = "${var.name}-logs-siem"

  message_storage_policy {
    allowed_persistence_regions = [var.region]
  }
}

resource "google_logging_project_sink" "siem" {
  count = var.siem_export ? 1 : 0

  project                = var.project_id
  name                   = "${var.name}-logs-siem"
  description            = "Export egress control logs to the SIEM topic"
  destination            = "pubsub.googleapis.com/${google_pubsub_topic.siem[0].id}"
  filter                 = local.egress_log_filter
  unique_writer_identity = true
}

resource "google_pubsub_topic_iam_member" "siem_sink_publisher" {
  count = var.siem_export ? 1 : 0

  project = var.project_id
  topic   = google_pubsub_topic.siem[0].name
  role    = "roles/pubsub.publisher"
  member  = google_logging_project_sink.siem[0].writer_identity
}

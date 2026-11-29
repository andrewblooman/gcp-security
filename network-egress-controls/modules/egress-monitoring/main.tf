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
      filter = <<-EOT
        resource.type="networkservices.googleapis.com/Gateway"
        httpRequest.status=403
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

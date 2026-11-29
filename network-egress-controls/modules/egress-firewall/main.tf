# Step 3 of the design: Cloud NGFW decides what can never be reached. Rules run
# lowest priority number first: deny bad destinations, allow what is needed,
# deny the rest. Every rule logs.
#
#   100+   deny threat intelligence lists (100-190)
#   200    deny restricted countries
#   300    allow internal ranges
#   310    allow private.googleapis.com
#   400    allow web (80/443) for proxy-routed service accounts, from the workload subnet only
#   500+   allow non-web FQDN/port per service account
#   10000  deny everything else

resource "google_compute_network_firewall_policy" "this" {
  project     = var.project_id
  name        = var.name
  description = "Egress controls: threat lists, countries, default deny"
}

resource "google_compute_network_firewall_policy_association" "this" {
  project           = var.project_id
  name              = "${var.name}-association"
  firewall_policy   = google_compute_network_firewall_policy.this.name
  attachment_target = var.network_id
}

locals {
  threat_rules = { for i, list in var.threat_intelligence_lists : list => 100 + i * 10 }
}

resource "google_compute_network_firewall_policy_rule" "deny_threat_intel" {
  for_each = local.threat_rules

  project         = var.project_id
  firewall_policy = google_compute_network_firewall_policy.this.name
  rule_name       = "deny-${each.key}"
  description     = "Deny ${each.key}"
  priority        = each.value
  direction       = "EGRESS"
  action          = "deny"
  enable_logging  = true

  match {
    dest_threat_intelligences = [each.key]
    layer4_configs {
      ip_protocol = "all"
    }
  }
}

resource "google_compute_network_firewall_policy_rule" "deny_countries" {
  count = length(var.denied_region_codes) > 0 ? 1 : 0

  project         = var.project_id
  firewall_policy = google_compute_network_firewall_policy.this.name
  rule_name       = "deny-restricted-countries"
  description     = "Deny restricted countries (geolocation reduces risk, it is not the main defence)"
  priority        = 200
  direction       = "EGRESS"
  action          = "deny"
  enable_logging  = true

  match {
    dest_region_codes = var.denied_region_codes
    layer4_configs {
      ip_protocol = "all"
    }
  }
}

resource "google_compute_network_firewall_policy_rule" "allow_internal" {
  count = length(var.internal_ranges) > 0 ? 1 : 0

  project         = var.project_id
  firewall_policy = google_compute_network_firewall_policy.this.name
  rule_name       = "allow-internal"
  priority        = 300
  direction       = "EGRESS"
  action          = "allow"
  enable_logging  = true

  match {
    dest_ip_ranges = var.internal_ranges
    layer4_configs {
      ip_protocol = "all"
    }
  }
}

resource "google_compute_network_firewall_policy_rule" "allow_private_google_apis" {
  count = var.allow_private_google_apis ? 1 : 0

  project         = var.project_id
  firewall_policy = google_compute_network_firewall_policy.this.name
  rule_name       = "allow-private-googleapis"
  priority        = 310
  direction       = "EGRESS"
  action          = "allow"
  enable_logging  = true

  match {
    dest_ip_ranges = ["199.36.153.8/30"]
    layer4_configs {
      ip_protocol = "tcp"
      ports       = ["443"]
    }
  }
}

# count uses the list length (known at plan even when the emails are not);
# deduplicate only in the value.
resource "google_compute_network_firewall_policy_rule" "allow_web_via_proxy" {
  count = length(var.web_service_accounts) > 0 ? 1 : 0

  project                 = var.project_id
  firewall_policy         = google_compute_network_firewall_policy.this.name
  rule_name               = "allow-web-via-proxy"
  description             = "Web traffic the proxy route sends to SWP; SWP makes the final decision"
  priority                = 400
  direction               = "EGRESS"
  action                  = "allow"
  enable_logging          = true
  target_service_accounts = distinct(var.web_service_accounts)

  match {
    src_ip_ranges  = var.web_source_ranges
    dest_ip_ranges = ["0.0.0.0/0"]
    layer4_configs {
      ip_protocol = "tcp"
      ports       = ["80", "443"]
    }
  }
}

resource "google_compute_network_firewall_policy_rule" "allow_fqdn" {
  for_each = var.fqdn_allows

  project                 = var.project_id
  firewall_policy         = google_compute_network_firewall_policy.this.name
  rule_name               = "allow-${each.key}"
  priority                = each.value.priority
  direction               = "EGRESS"
  action                  = "allow"
  enable_logging          = true
  target_service_accounts = each.value.service_accounts

  match {
    dest_fqdns = each.value.fqdns
    layer4_configs {
      ip_protocol = each.value.protocol
      ports       = each.value.ports
    }
  }
}

resource "google_compute_network_firewall_policy_rule" "deny_all" {
  count = var.final_deny ? 1 : 0

  project         = var.project_id
  firewall_policy = google_compute_network_firewall_policy.this.name
  rule_name       = "deny-all-egress"
  priority        = 10000
  direction       = "EGRESS"
  action          = "deny"
  enable_logging  = true

  match {
    dest_ip_ranges = ["0.0.0.0/0"]
    layer4_configs {
      ip_protocol = "all"
    }
  }
}

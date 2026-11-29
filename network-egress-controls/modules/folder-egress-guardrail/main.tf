# Folder-level guardrail. The network firewall policy only protects the VPC it
# is attached to, so stolen credentials could create a new VPC (or use the
# default network) and go straight out. Hierarchical policies are evaluated
# before network policies and can't be overridden from inside a project.
#
#   1000   goto_next  internal ranges + private.googleapis.com, every VPC
#   1100   goto_next  anything, from approved VPCs (their own controls decide)
#   65000  deny       all other egress
#
# The goto_next rules don't log: they decide nothing, and the VPC's own rules
# log the final outcome. The deny logs.
#
# This cuts off internet egress for every other VPC in the folder. Roll it out
# on a non-production folder first.

resource "google_compute_firewall_policy" "this" {
  parent      = "folders/${var.folder_id}"
  short_name  = var.name
  description = "Egress guardrail: only approved VPCs reach the internet, through their own controls"
}

resource "google_compute_firewall_policy_association" "this" {
  name              = "${var.name}-folder"
  firewall_policy   = google_compute_firewall_policy.this.id
  attachment_target = "folders/${var.folder_id}"
}

resource "google_compute_firewall_policy_rule" "internal" {
  firewall_policy = google_compute_firewall_policy.this.name
  description     = "Internal and private Google API traffic: hand down to the VPC's own rules"
  priority        = 1000
  direction       = "EGRESS"
  action          = "goto_next"
  enable_logging  = false

  match {
    dest_ip_ranges = var.internal_ranges
    layer4_configs {
      ip_protocol = "all"
    }
  }
}

resource "google_compute_firewall_policy_rule" "approved_networks" {
  firewall_policy  = google_compute_firewall_policy.this.name
  description      = "Approved VPCs: their proxy routing and network firewall policy decide"
  priority         = 1100
  direction        = "EGRESS"
  action           = "goto_next"
  enable_logging   = false
  target_resources = var.approved_networks

  match {
    dest_ip_ranges = ["0.0.0.0/0"]
    layer4_configs {
      ip_protocol = "all"
    }
  }
}

resource "google_compute_firewall_policy_rule" "deny_all" {
  firewall_policy = google_compute_firewall_policy.this.name
  description     = "No internet egress from any other VPC in the folder"
  priority        = 65000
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

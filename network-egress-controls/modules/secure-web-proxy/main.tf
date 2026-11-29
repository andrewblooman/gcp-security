# Step 2 of the design: Secure Web Proxy in next hop mode. Routing sends tagged
# workloads to the proxy, so apps need no proxy settings and the packet keeps
# its real destination for the egress firewall to check. The proxy matches the
# HTTPS host from SNI; no decryption unless TLS inspection is added.

resource "google_network_security_gateway_security_policy" "this" {
  project     = var.project_id
  location    = var.region
  name        = var.name
  description = "Egress allow lists per service account. Default deny."
}

resource "google_network_security_url_lists" "this" {
  for_each = var.allow_rules

  project     = var.project_id
  location    = var.region
  name        = each.key
  description = coalesce(each.value.description, "Allowed domains for ${each.key}")
  values      = each.value.domains
}

resource "google_network_security_gateway_security_policy_rule" "this" {
  for_each = var.allow_rules

  project                 = var.project_id
  location                = var.region
  gateway_security_policy = google_network_security_gateway_security_policy.this.name
  name                    = each.key
  description             = coalesce(each.value.description, "Allow ${each.key} to its URL list")
  enabled                 = true
  priority                = each.value.priority
  basic_profile           = "ALLOW"

  session_matcher = format(
    "(%s) && inUrlList(host(), '%s')",
    join(" || ", [for sa in each.value.service_accounts : "source.matchServiceAccount('${sa}')"]),
    google_network_security_url_lists.this[each.key].id,
  )
}

resource "google_network_services_gateway" "this" {
  project                              = var.project_id
  location                             = var.region
  name                                 = var.name
  type                                 = "SECURE_WEB_GATEWAY"
  routing_mode                         = "NEXT_HOP_ROUTING_MODE"
  addresses                            = [var.address]
  ports                                = var.ports
  network                              = var.network_id
  subnetwork                           = var.subnetwork_id
  gateway_security_policy              = google_network_security_gateway_security_policy.this.id
  certificate_urls                     = var.certificate_urls
  labels                               = var.labels
  delete_swg_autogen_router_on_destroy = true
}

# The VPC's way out to the internet. Untagged (route_tag = null), it applies to
# every VM, so egress controls can't be skipped by forgetting a tag. Exceptions
# opt OUT with a more preferred, tagged route (the non-web path).
resource "google_compute_route" "via_proxy" {
  project      = var.project_id
  name         = "${var.name}-via-swp"
  network      = var.network_id
  dest_range   = "0.0.0.0/0"
  next_hop_ilb = var.address
  priority     = var.route_priority
  tags         = var.route_tag == null ? null : [var.route_tag]

  depends_on = [google_network_services_gateway.this]
}

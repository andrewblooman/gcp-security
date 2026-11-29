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

# Force internet traffic from the proxied ranges to the proxy. Policy-based
# routes are evaluated before static routes and match on source range, not on
# tags or service accounts, so whoever creates a VM can't opt out of them. Only
# the listed subnets are affected: the proxy-only subnet (Envoy) and the
# non-web subnet keep normal routing.
locals {
  sources = { for i, cidr in var.proxied_source_ranges : tostring(i) => cidr }

  bypasses = merge([
    for i, src in var.proxied_source_ranges : {
      for j, dst in var.bypass_dest_ranges : "${i}-${j}" => { src = src, dst = dst }
    }
  ]...)
}

resource "google_network_connectivity_policy_based_route" "via_proxy" {
  for_each = local.sources

  project         = var.project_id
  name            = "${var.name}-via-swp-${each.key}"
  description     = "Internet traffic from ${each.value} goes through Secure Web Proxy"
  network         = var.network_id
  priority        = var.route_priority
  next_hop_ilb_ip = var.address

  filter {
    protocol_version = "IPV4"
    src_range        = each.value
    dest_range       = "0.0.0.0/0"
  }

  depends_on = [google_network_services_gateway.this]
}

# Internal and Google API traffic keeps normal routing (wins on priority)
resource "google_network_connectivity_policy_based_route" "bypass" {
  for_each = local.bypasses

  project               = var.project_id
  name                  = "${var.name}-bypass-${each.key}"
  description           = "${each.value.src} to ${each.value.dst} skips the proxy"
  network               = var.network_id
  priority              = var.bypass_priority
  next_hop_other_routes = "DEFAULT_ROUTING"

  filter {
    protocol_version = "IPV4"
    src_range        = each.value.src
    dest_range       = each.value.dst
  }
}

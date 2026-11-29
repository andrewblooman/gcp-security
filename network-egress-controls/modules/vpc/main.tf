# Firewall policies are evaluated BEFORE classic VPC firewall rules, so an old
# classic egress allow rule cannot quietly override the egress policy.
resource "google_compute_network" "this" {
  project                                   = var.project_id
  name                                      = var.name
  auto_create_subnetworks                   = false
  routing_mode                              = "REGIONAL"
  network_firewall_policy_enforcement_order = "BEFORE_CLASSIC_FIREWALL"
}

resource "google_compute_subnetwork" "workloads" {
  project                  = var.project_id
  name                     = "${var.name}-workloads"
  region                   = var.region
  network                  = google_compute_network.this.id
  ip_cidr_range            = var.workload_subnet_cidr
  private_ip_google_access = true

  log_config {
    aggregation_interval = "INTERVAL_5_SEC"
    flow_sampling        = var.flow_log_sampling
    metadata             = "INCLUDE_ALL_METADATA"
  }
}

resource "google_compute_subnetwork" "proxy_only" {
  project       = var.project_id
  name          = "${var.name}-proxy-only"
  region        = var.region
  network       = google_compute_network.this.id
  ip_cidr_range = var.proxy_only_subnet_cidr
  purpose       = "REGIONAL_MANAGED_PROXY"
  role          = "ACTIVE"
}

# ---- Non-web egress path: own subnet + NAT, never on the proxy route --------

resource "google_compute_subnetwork" "nonweb" {
  count = var.nonweb_subnet_cidr == null ? 0 : 1

  project                  = var.project_id
  name                     = "${var.name}-nonweb"
  region                   = var.region
  network                  = google_compute_network.this.id
  ip_cidr_range            = var.nonweb_subnet_cidr
  private_ip_google_access = true

  log_config {
    aggregation_interval = "INTERVAL_5_SEC"
    flow_sampling        = var.flow_log_sampling
    metadata             = "INCLUDE_ALL_METADATA"
  }
}

resource "google_compute_router" "nonweb" {
  count = var.nonweb_subnet_cidr == null ? 0 : 1

  project = var.project_id
  name    = "${var.name}-nonweb"
  region  = var.region
  network = google_compute_network.this.id
}

# NAT covers ONLY the non-web subnet. The egress firewall still denies
# everything from it except the FQDN/port allows.
resource "google_compute_router_nat" "nonweb" {
  count = var.nonweb_subnet_cidr == null ? 0 : 1

  project                            = var.project_id
  name                               = "${var.name}-nonweb"
  region                             = var.region
  router                             = google_compute_router.nonweb[0].name
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "LIST_OF_SUBNETWORKS"

  subnetwork {
    name                    = google_compute_subnetwork.nonweb[0].id
    source_ip_ranges_to_nat = ["ALL_IP_RANGES"]
  }

  log_config {
    enable = true
    filter = "ALL"
  }
}

# Non-web workloads opt out of the proxy route: SFTP and similar can't go
# through a web proxy. The egress firewall still only allows their FQDN/port.
resource "google_compute_route" "nonweb_bypass" {
  count = var.nonweb_subnet_cidr == null ? 0 : 1

  project          = var.project_id
  name             = "${var.name}-nonweb-bypass"
  network          = google_compute_network.this.id
  dest_range       = "0.0.0.0/0"
  next_hop_gateway = "default-internet-gateway"
  priority         = var.nonweb_route_priority
  tags             = [var.nonweb_route_tag]
}

# ---- Private Google Access via private.googleapis.com ----------------------

resource "google_dns_managed_zone" "googleapis" {
  count = var.private_google_access_dns ? 1 : 0

  project     = var.project_id
  name        = "${var.name}-googleapis"
  dns_name    = "googleapis.com."
  description = "Send Google API traffic to private.googleapis.com"
  visibility  = "private"

  private_visibility_config {
    networks {
      network_url = google_compute_network.this.id
    }
  }
}

resource "google_dns_record_set" "private_googleapis" {
  count = var.private_google_access_dns ? 1 : 0

  project      = var.project_id
  managed_zone = google_dns_managed_zone.googleapis[0].name
  name         = "private.googleapis.com."
  type         = "A"
  ttl          = 300
  rrdatas      = ["199.36.153.8", "199.36.153.9", "199.36.153.10", "199.36.153.11"]
}

resource "google_dns_record_set" "googleapis_wildcard" {
  count = var.private_google_access_dns ? 1 : 0

  project      = var.project_id
  managed_zone = google_dns_managed_zone.googleapis[0].name
  name         = "*.googleapis.com."
  type         = "CNAME"
  ttl          = 300
  rrdatas      = ["private.googleapis.com."]
}

# More specific than the proxy's 0.0.0.0/0 route, so API traffic goes direct
resource "google_compute_route" "private_googleapis" {
  count = var.private_google_access_dns ? 1 : 0

  project          = var.project_id
  name             = "${var.name}-private-googleapis"
  network          = google_compute_network.this.id
  dest_range       = "199.36.153.8/30"
  next_hop_gateway = "default-internet-gateway"
}

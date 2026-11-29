locals {
  apis = [
    "compute.googleapis.com",
    "iam.googleapis.com",
    "networksecurity.googleapis.com",
    "networkservices.googleapis.com",
    "certificatemanager.googleapis.com",
    "dns.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
    "orgpolicy.googleapis.com",
    "pubsub.googleapis.com",
    "iap.googleapis.com",
  ]

  test_vm_apps = var.create_test_vm ? {
    egress-test = {
      priority         = 1000
      service_accounts = [google_service_account.test_vm[0].email]
      domains          = var.test_vm_domains
      description      = "Test VM: allowed domains for the rollout checks"
    }
  } : {}
}

resource "google_project_service" "this" {
  for_each = toset(local.apis)

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

# ---- Network ----------------------------------------------------------------

module "vpc" {
  source = "../../modules/vpc"

  project_id             = var.project_id
  region                 = var.region
  name                   = var.network_name
  workload_subnet_cidr   = var.workload_subnet_cidr
  proxy_only_subnet_cidr = var.proxy_only_subnet_cidr
  nonweb_subnet_cidr     = var.nonweb_subnet_cidr

  depends_on = [google_project_service.this]
}

# ---- Step 1: close the other ways out ---------------------------------------

module "org_policies" {
  source = "../../modules/org-policies"
  count  = var.org_policy_parent == null ? 0 : 1

  parent = var.org_policy_parent

  depends_on = [google_project_service.this]
}

# ---- Step 2: domain allow lists (Secure Web Proxy, next hop mode) -----------

module "swp" {
  source = "../../modules/secure-web-proxy"

  project_id    = var.project_id
  region        = var.region
  network_id    = module.vpc.network_id
  subnetwork_id = module.vpc.workload_subnet_id
  address       = cidrhost(var.workload_subnet_cidr, 100)
  allow_rules   = merge(var.swp_apps, local.test_vm_apps)

  # The gateway needs the proxy-only subnet to exist first
  depends_on = [module.vpc]
}

# ---- Step 3: countries, threat lists, default deny (Cloud NGFW) -------------

module "egress_firewall" {
  source = "../../modules/egress-firewall"

  project_id           = var.project_id
  network_id           = module.vpc.network_id
  denied_region_codes  = var.denied_region_codes
  web_service_accounts = module.swp.service_accounts
  fqdn_allows          = var.fqdn_allows
  final_deny           = var.final_deny

  depends_on = [google_project_service.this]
}

# ---- Step 4: log and alert ---------------------------------------------------

module "monitoring" {
  source = "../../modules/egress-monitoring"

  project_id            = var.project_id
  region                = var.region
  network_id            = module.vpc.network_id
  notification_channels = var.notification_channels
  log_retention_days    = var.log_retention_days
  lock_log_bucket       = var.lock_log_bucket
  siem_export           = var.siem_export

  depends_on = [google_project_service.this]
}

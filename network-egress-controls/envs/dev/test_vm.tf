# A small VM on the workload subnet (on the proxy route) to run the Step 4 checks from:
#   curl -sI https://api.github.com          -> allowed
#   curl -sI https://example.com             -> refused by the proxy
# Reach it with: gcloud compute ssh egress-test --tunnel-through-iap --zone <zone>

resource "google_service_account" "test_vm" {
  count = var.create_test_vm ? 1 : 0

  project      = var.project_id
  account_id   = "egress-test"
  display_name = "Egress controls test VM"

  depends_on = [google_project_service.this]
}

resource "google_compute_instance" "test_vm" {
  count = var.create_test_vm ? 1 : 0

  project      = var.project_id
  name         = "egress-test"
  zone         = "${var.region}-a"
  machine_type = "e2-micro"
  tags         = module.swp.route_tag == null ? [] : [module.swp.route_tag]

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
    }
  }

  # No access_config block: no external IP
  network_interface {
    subnetwork = module.vpc.workload_subnet_id
  }

  service_account {
    email  = google_service_account.test_vm[0].email
    scopes = ["cloud-platform"]
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  metadata = {
    enable-oslogin         = "TRUE"
    block-project-ssh-keys = "TRUE"
  }

  depends_on = [module.swp]
}

# IAP TCP forwarding range, SSH to the test VM only
resource "google_compute_network_firewall_policy_rule" "iap_ssh" {
  count = var.create_test_vm ? 1 : 0

  project                 = var.project_id
  firewall_policy         = module.egress_firewall.policy_name
  rule_name               = "allow-iap-ssh-test-vm"
  priority                = 20
  direction               = "INGRESS"
  action                  = "allow"
  enable_logging          = true
  target_service_accounts = [google_service_account.test_vm[0].email]

  match {
    src_ip_ranges = ["35.235.240.0/20"]
    layer4_configs {
      ip_protocol = "tcp"
      ports       = ["22"]
    }
  }
}

# Two small VMs on the workload subnet to prove the controls (see README, "Proving it"):
#   egress-test       allow-listed service account: only its domains, through the proxy
#   egress-test-nosa  no service account, no tags (an attacker's VM): no internet at all
# Reach them with the commands in `terraform output test_vms`.

locals {
  test_vms = var.create_test_vm ? {
    egress-test      = { with_sa = true }
    egress-test-nosa = { with_sa = false }
  } : {}
}

resource "google_service_account" "test_vm" {
  count = var.create_test_vm ? 1 : 0

  project      = var.project_id
  account_id   = "egress-test"
  display_name = "Egress controls test VM"

  depends_on = [google_project_service.this]
}

resource "google_compute_instance" "test_vm" {
  for_each = local.test_vms

  project      = var.project_id
  name         = each.key
  zone         = "${var.region}-a"
  machine_type = "e2-micro"

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
    }
  }

  network_interface {
    subnetwork = module.vpc.workload_subnet_id

    # Test only: proves an external IP doesn't bypass the proxy or the firewall
    dynamic "access_config" {
      for_each = var.test_vm_external_ip ? [1] : []
      content {}
    }
  }

  dynamic "service_account" {
    for_each = each.value.with_sa ? [1] : []
    content {
      email  = google_service_account.test_vm[0].email
      scopes = ["cloud-platform"]
    }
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

# SSH from the IAP TCP forwarding range only. Untargeted, because the no-SA VM
# has no service account to target; OS Login still controls who can log in.
resource "google_compute_network_firewall_policy_rule" "iap_ssh" {
  count = var.create_test_vm ? 1 : 0

  project         = var.project_id
  firewall_policy = module.egress_firewall.policy_name
  rule_name       = "allow-iap-ssh"
  priority        = 20
  direction       = "INGRESS"
  action          = "allow"
  enable_logging  = true

  match {
    src_ip_ranges = ["35.235.240.0/20"]
    layer4_configs {
      ip_protocol = "tcp"
      ports       = ["22"]
    }
  }
}

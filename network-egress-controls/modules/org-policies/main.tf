# Step 1 of the design: close the ways around the proxy. These break anything
# that relies on direct internet access, so roll out folder by folder.

resource "google_org_policy_policy" "vm_external_ip" {
  count = var.deny_vm_external_ip ? 1 : 0

  name   = "${var.parent}/policies/compute.vmExternalIpAccess"
  parent = var.parent

  spec {
    rules {
      deny_all = "TRUE"
    }
  }
}

resource "google_org_policy_policy" "run_vpc_egress" {
  count = var.require_run_all_traffic_egress ? 1 : 0

  name   = "${var.parent}/policies/run.allowedVPCEgress"
  parent = var.parent

  spec {
    rules {
      values {
        allowed_values = ["all-traffic"]
      }
    }
  }
}

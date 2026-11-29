output "policies" {
  description = "Org policy names set by this module."
  value = compact([
    one(google_org_policy_policy.vm_external_ip[*].name),
    one(google_org_policy_policy.run_vpc_egress[*].name),
  ])
}

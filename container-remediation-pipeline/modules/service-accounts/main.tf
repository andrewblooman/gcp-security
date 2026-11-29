resource "google_service_account" "this" {
  for_each = var.accounts

  project      = var.project_id
  account_id   = each.key
  display_name = coalesce(each.value.display_name, each.key)
  description  = each.value.description
}

locals {
  project_roles = merge([
    for name, account in var.accounts : {
      for role in account.project_roles : "${name} ${role}" => { name = name, role = role }
    }
  ]...)
}

resource "google_project_iam_member" "this" {
  for_each = local.project_roles

  project = var.project_id
  role    = each.value.role
  member  = google_service_account.this[each.value.name].member
}

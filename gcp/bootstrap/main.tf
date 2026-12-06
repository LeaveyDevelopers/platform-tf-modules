resource "google_project_service" "enabled" {
  for_each = var.services

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

resource "google_storage_bucket" "this" {
  project                     = var.project_id
  name                        = var.bucket_name
  location                    = var.location
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false

  versioning {
    enabled = true
  }

  lifecycle_rule {
    condition {
      days_since_noncurrent_time = 90
      with_state                 = "ARCHIVED"
    }
    action {
      type = "Delete"
    }
  }

  depends_on = [google_project_service.enabled]
}

resource "google_storage_bucket_iam_member" "this" {
  for_each = var.bucket_iam_members

  bucket = google_storage_bucket.this.name
  role   = each.value.role
  member = each.value.member

  dynamic "condition" {
    for_each = each.value.condition[*]
    content {
      title       = condition.value.title
      expression  = condition.value.expression
      description = condition.value.description
    }
  }
}

resource "google_billing_budget" "this" {
  for_each = var.budget == null ? {} : { monthly = var.budget }

  billing_account = each.value.billing_account_id
  display_name    = each.value.display_name

  budget_filter {
    projects = each.value.projects
  }

  amount {
    specified_amount {
      currency_code = each.value.currency_code
      units         = each.value.units
    }
  }

  dynamic "threshold_rules" {
    for_each = each.value.thresholds
    content {
      threshold_percent = threshold_rules.value.threshold_percent
      spend_basis       = threshold_rules.value.spend_basis
    }
  }

  depends_on = [google_project_service.enabled]
}

resource "google_billing_account_iam_member" "this" {
  for_each = var.budget == null ? {} : var.budget.iam_members

  billing_account_id = var.budget.billing_account_id
  role               = each.value.role
  member             = each.value.member
}

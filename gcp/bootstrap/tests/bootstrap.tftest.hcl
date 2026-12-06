mock_provider "google" {}

variables {
  project_id  = "example-project"
  bucket_name = "example-project-terraform-state"
  location    = "us-central1"
  services    = ["storage.googleapis.com", "billingbudgets.googleapis.com"]
}

run "state_and_services" {
  command = plan

  variables {
    bucket_iam_members = {
      plan = {
        role   = "roles/storage.objectViewer"
        member = "serviceAccount:example-plan@example-project.iam.gserviceaccount.com"
        condition = {
          title      = "example-env-state-read"
          expression = "resource.type == 'storage.googleapis.com/Bucket' || resource.name.startsWith('projects/_/buckets/example-project-terraform-state/objects/example-env/')"
        }
      }
    }
  }

  assert {
    condition = (
      toset(keys(google_project_service.enabled)) == var.services &&
      alltrue([for service in google_project_service.enabled : service.project == var.project_id && !service.disable_on_destroy]) &&
      output.enabled_project_id == var.project_id
    )
    error_message = "The configured APIs must be enabled in the expected project and remain enabled after removal."
  }

  assert {
    condition = (
      output.bucket_name == var.bucket_name &&
      upper(google_storage_bucket.this.location) == upper(var.location) &&
      google_storage_bucket.this.versioning[0].enabled &&
      google_storage_bucket.this.uniform_bucket_level_access &&
      google_storage_bucket.this.public_access_prevention == "enforced" &&
      !google_storage_bucket.this.force_destroy &&
      one(one(google_storage_bucket.this.lifecycle_rule).condition).days_since_noncurrent_time == 90 &&
      one(one(google_storage_bucket.this.lifecycle_rule).condition).with_state == "ARCHIVED" &&
      one(one(google_storage_bucket.this.lifecycle_rule).action).type == "Delete"
    )
    error_message = "The state bucket must retain versioning, access safeguards, and the 90-day archived-object lifecycle."
  }

  assert {
    condition = (
      google_storage_bucket_iam_member.this["plan"].bucket == var.bucket_name &&
      google_storage_bucket_iam_member.this["plan"].role == var.bucket_iam_members["plan"].role &&
      google_storage_bucket_iam_member.this["plan"].member == var.bucket_iam_members["plan"].member &&
      google_storage_bucket_iam_member.this["plan"].condition[0].title == var.bucket_iam_members["plan"].condition.title &&
      google_storage_bucket_iam_member.this["plan"].condition[0].expression == var.bucket_iam_members["plan"].condition.expression &&
      length(google_billing_budget.this) == 0 &&
      length(google_billing_account_iam_member.this) == 0
    )
    error_message = "The state grant must preserve its IAM condition, and billing resources must be optional."
  }
}

run "monthly_budget" {
  command = plan

  variables {
    budget = {
      billing_account_id = "000000-000000-000000"
      display_name       = "Example monthly budget"
      projects           = ["projects/123456789012"]
      units              = "10"
      iam_members = {
        administrator = {
          role   = "roles/billing.costsManager"
          member = "serviceAccount:example-admin@example-project.iam.gserviceaccount.com"
        }
      }
    }
  }

  assert {
    condition = (
      google_billing_budget.this["monthly"].billing_account == var.budget.billing_account_id &&
      toset(google_billing_budget.this["monthly"].budget_filter[0].projects) == var.budget.projects &&
      google_billing_budget.this["monthly"].amount[0].specified_amount[0].currency_code == "USD" &&
      google_billing_budget.this["monthly"].amount[0].specified_amount[0].units == "10" &&
      toset([for rule in google_billing_budget.this["monthly"].threshold_rules : rule.threshold_percent]) == toset([0.5, 0.9, 1.0]) &&
      one([for rule in google_billing_budget.this["monthly"].threshold_rules : rule.threshold_percent if rule.spend_basis == "FORECASTED_SPEND"]) == 1.0
    )
    error_message = "The budget must keep its project filter, amount, and current and forecasted spend thresholds."
  }

  assert {
    condition = (
      google_billing_account_iam_member.this["administrator"].billing_account_id == var.budget.billing_account_id &&
      google_billing_account_iam_member.this["administrator"].role == "roles/billing.costsManager" &&
      google_billing_account_iam_member.this["administrator"].member == var.budget.iam_members["administrator"].member
    )
    error_message = "The billing IAM grant must target the configured account and member."
  }
}

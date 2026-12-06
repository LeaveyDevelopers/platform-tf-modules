# GCP bootstrap

Enables project APIs and creates a Terraform state bucket with versioning, uniform bucket-level access, and public access prevention. The bucket deletes archived object generations 90 days after they become noncurrent. Optional IAM grants can restrict access to specific state prefixes. The module also supports an optional monthly billing budget and billing account IAM.

```hcl
module "bootstrap" {
  source = "git::https://github.com/LeaveyDevelopers/platform-tf-modules.git//gcp/bootstrap?ref=v1.0.0"

  project_id  = "example-project"
  services    = ["storage.googleapis.com", "billingbudgets.googleapis.com"]
  bucket_name = "example-project-terraform-state"
  location    = "us-central1"

  bucket_iam_members = {
    reader = {
      role   = "roles/storage.objectViewer"
      member = "serviceAccount:example-reader@example-project.iam.gserviceaccount.com"
    }
  }

  budget = {
    billing_account_id = "000000-000000-000000"
    display_name       = "Example monthly budget"
    projects           = ["projects/123456789012"]
    units              = "10"
  }
}
```

Configure this caller's state backend separately. Choose the APIs for the calling stack and include the Billing Budgets API when creating a budget.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `project_id` | string | `null` | Project for the APIs and bucket. Null uses the provider project. |
| `services` | set(string) | Required | API names to enable. Removed entries stay enabled in Google Cloud. |
| `bucket_name` | string | Required | Globally unique state bucket name |
| `location` | string | Required | State bucket location |
| `bucket_iam_members` | map(object) | `{}` | Entries have `role`, `member`, and an optional `condition` with `title`, `expression`, and optional `description`. |
| `budget` | object | `null` | Set `billing_account_id`, `display_name`, `projects` (qualified project numbers), and `units` (whole currency units as a string). |

Optional budget fields include `currency_code` (default `USD`), `thresholds` (entries with `threshold_percent` and optional `spend_basis`), and `iam_members` (a map of entries with `role` and `member`). The default thresholds are 50% and 90% of current spend and 100% of forecasted spend.

## Outputs

| Name | Value |
| --- | --- |
| `bucket_name` | State bucket name |
| `enabled_project_id` | The input project ID, including null when inheriting the provider project, with a dependency on API enablement. Pass it to modules that require those APIs. |

## Resource addresses

Prefix these addresses with the module call address in the root configuration.

- `google_project_service.enabled["<service>"]`
- `google_storage_bucket.this`
- `google_storage_bucket_iam_member.this["<key>"]`
- `google_billing_budget.this["monthly"]`
- `google_billing_account_iam_member.this["<key>"]`

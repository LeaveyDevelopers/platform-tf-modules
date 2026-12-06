# GitHub Actions identity

Creates one workload identity pool and one GitHub Actions OIDC provider. Supply a CEL condition that restricts accepted tokens to your repository or owner. For separate pools per environment, call the module with `for_each` in the root configuration.

```hcl
module "github_identity" {
  source = "git::https://github.com/LeaveyDevelopers/platform-tf-modules.git//gcp/github-identity?ref=v1.0.0"

  project_id        = "example-project"
  pool_id           = "example-pool"
  pool_display_name = "GitHub Actions"
  provider_id       = "example-provider"
  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.repository" = "assertion.repository"
  }
  attribute_condition = "assertion.repository == 'example-owner/example-repository'"

  service_accounts = {
    deploy = {
      account_id   = "example-deploy"
      display_name = "GitHub deploy"
    }
  }
  bindings = {
    deploy = {
      account_key = "deploy"
      attribute   = "repository"
      value       = "example-owner/example-repository"
    }
  }
}
```

Enable the IAM, IAM Credentials, and Security Token Service APIs in the calling configuration. The caller manages any permissions the service accounts need on other resources.

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `project_id` | string | `null` | Project for the pool and provider. Null uses the provider project. |
| `pool_id` | string | Required | Workload identity pool ID |
| `pool_display_name` | string | Required | Pool display name |
| `pool_description` | string | `null` | Pool description |
| `provider_id` | string | Required | OIDC provider ID |
| `provider_display_name` | string | `null` | OIDC provider display name |
| `attribute_mapping` | map(string) | Required | Map of target attributes to GitHub token expressions |
| `attribute_condition` | string | Required | CEL condition limiting accepted GitHub tokens |
| `service_accounts` | map(object) | `{}` | Each entry specifies `account_id`, `display_name`, and optional `project_id` defaulting to the provider project. |
| `bindings` | map(object) | `{}` | Each entry specifies `attribute` without the `attribute.` prefix, `value`, and either `account_key` or the full `service_account_id` of an existing account. |

## Outputs

| Name | Value |
| --- | --- |
| `pool_name` | Fully qualified workload identity pool name |
| `provider_name` | Fully qualified provider name for GitHub Actions authentication |
| `service_accounts` | Map keyed by the input account key with `name`, `email`, and `member` for each account |

## Resource addresses

Prefix these addresses with the module call address in the root configuration.

- `google_iam_workload_identity_pool.this`
- `google_iam_workload_identity_pool_provider.this`
- `google_service_account.this["<account-key>"]`
- `google_service_account_iam_member.workload_identity["<binding-key>"]`

# Secret Manager

Creates Secret Manager secret containers with automatic or explicitly located replication and optional accessor IAM grants. Each secret retains Terraform `prevent_destroy = true`. Secret values are provisioned outside this module.

Requires Terraform >= 1.10 and Google provider ~> 7.0. Configure the Google provider in the calling root module.

```hcl
module "secrets" {
  source = "git::https://github.com/LeaveyDevelopers/platform-tf-modules.git//gcp/secrets?ref=v1.0.0"

  project_id = var.project_id
  secrets = {
    "<DATABASE_SECRET_ID>" = {}
    "<MIGRATOR_SECRET_ID>" = {
      labels = { component = "migration" }
    }
  }
  accessor_members = {
    runtime = {
      secret_id = "<DATABASE_SECRET_ID>"
      member    = var.runtime_service_account_member
    }
    migrator = {
      secret_id = "<MIGRATOR_SECRET_ID>"
      member    = var.migrator_service_account_member
    }
  }
}
```

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `project_id` | `string` | `null` | Secret project. Null inherits the provider project. |
| `secrets` | `map(object)` | required | Secret ID to config. `labels` is an optional string map. `replica_locations` is an optional string set, defaulting to empty for automatic replication. |
| `accessor_members` | `map(object)` | `{}` | Stable grant key to `{ secret_id, member }`. Each secret ID must exist in `secrets`. |

A nonempty `replica_locations` set selects user-managed replication at those locations. Preserve the existing replication policy when adopting a secret, because changing replication can require replacement. See [variables.tf](variables.tf) for the exact input types.

## Outputs

| Name | Purpose |
| --- | --- |
| `secret_ids` | Map of secret IDs keyed by secret ID. |
| `secret_names` | Map of full secret resource names keyed by secret ID. |

## Resource addresses

| Address inside the module | Instance key |
| --- | --- |
| `google_secret_manager_secret.this["<secret-id>"]` | Each key in `secrets`. |
| `google_secret_manager_secret_iam_member.accessor["<grant-key>"]` | Each key in `accessor_members`. |

For example, move an existing secret and its grant using the destination keys supplied in the module call.

```hcl
moved {
  from = google_secret_manager_secret.database
  to   = module.secrets.google_secret_manager_secret.this["<DATABASE_SECRET_ID>"]
}

moved {
  from = google_secret_manager_secret_iam_member.database_reader
  to   = module.secrets.google_secret_manager_secret_iam_member.accessor["runtime"]
}
```

Keep the module call and its secret configuration present while using Terraform's `prevent_destroy` protection.

## Verification

```sh
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
terraform test
```

The tests use a mocked Google provider and plan assertions for automatic replication, accessor grants, labels and explicit replica locations.

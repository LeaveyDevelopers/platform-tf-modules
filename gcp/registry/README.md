# Artifact Registry

Creates a Docker repository and optional IAM member grants. Set `create_repository = false` to manage grants on an existing repository.

Requires Terraform >= 1.10 and Google provider ~> 7.0. Configure the Google provider in the calling root module.

```hcl
module "registry" {
  source = "git::https://github.com/LeaveyDevelopers/platform-tf-modules.git//gcp/registry?ref=v1.0.0"

  project_id    = var.project_id
  location      = var.region
  repository_id = var.repository_id
  description   = "Container images built by GitHub Actions."

  cleanup_policy_dry_run = false
  cleanup_policies = {
    keep-recent = {
      action               = "KEEP"
      most_recent_versions = { keep_count = 10 }
    }
    delete-old = {
      action    = "DELETE"
      condition = { tag_state = "ANY", older_than = "2592000s" }
    }
  }
  iam_members = {
    deploy = {
      role   = "roles/artifactregistry.writer"
      member = var.deploy_service_account_member
    }
  }
}
```

## Inputs

| Name | Type | Default | Purpose |
| --- | --- | --- | --- |
| `project_id` | `string` | `null` | Project for repository and IAM. Null inherits the provider project. |
| `location` | `string` | required | Repository location. |
| `repository_id` | `string` | required | Managed or existing repository ID. |
| `description` | `string` | `null` | Repository description. |
| `create_repository` | `bool` | `true` | Create the repository. False manages IAM on an existing repository. |
| `cleanup_policy_dry_run` | `bool` | `null` | Pass through the cleanup dry-run setting. Null preserves the provider default. |
| `cleanup_policies` | `map(object)` | `{}` | Policy ID to `action`, optional `condition` with `tag_state` and `older_than`, or optional `most_recent_versions` with `keep_count`. |
| `iam_members` | `map(object)` | `{}` | Stable grant key to `{ role, member }`. |
| `iam_repository` | `string` | `null` | Exact IAM `repository` argument. Null selects the managed repository's full name, or the existing repository ID. |

The types and optional attributes are defined in [variables.tf](variables.tf). For adoption, preserve the existing provider configuration, project argument, location, description and cleanup settings. A caller can pass `iam_repository = var.repository_id` to retain an IAM resource's short repository argument. Repository creation remains a dependency of IAM even with this override.

## Outputs

| Name | Purpose |
| --- | --- |
| `repository_id` | Managed or existing repository ID. |
| `repository_name` | Managed repository full resource name, or null for an existing repository. |

## Resource addresses

| Address inside the module | Instance key |
| --- | --- |
| `google_artifact_registry_repository.this["repository"]` | Present when `create_repository` is true. |
| `google_artifact_registry_repository_iam_member.this["<grant-key>"]` | Each key in `iam_members`. |

For example, a consumer can move its existing repository with the following block. Add a corresponding move for every existing IAM grant.

```hcl
moved {
  from = google_artifact_registry_repository.images
  to   = module.registry.google_artifact_registry_repository.this["repository"]
}
```

## Verification

```sh
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
terraform test
```

The tests use a mocked Google provider and plan assertions for cleanup policies, IAM grants and external repositories.

# Adopt the GCP modules

Use the existing root provider configuration, including default labels, and the existing state backend. In the same change, replace the resource blocks named in `from` with the module calls, add the `moved` blocks, and update the root references listed below. Restore existing identifiers where marked `EXISTING_…`. Use the addresses and keys from your state for any additional environments. The expected resource totals are 0 to add, 0 to change, and 0 to destroy. Check the plan for each existing state before applying the refactor.

## website/bootstrap

Keep the root variables, `local.prefix`, `local.services`, and `data.google_project.current`. Copy the pool and provider IDs from the original configuration into the marked inputs. The original Google provider supplies the project to all three modules through inheritance. The API dependency flows through `enabled_project_id`, so the bootstrap module can also consume account outputs.

```hcl
module "github_identity" {
  source = "git::https://github.com/LeaveyDevelopers/platform-tf-modules.git//gcp/github-identity?ref=v1.0.0"

  project_id            = module.bootstrap.enabled_project_id
  pool_id               = "EXISTING_WEBSITE_POOL_ID"
  pool_display_name     = "GitHub Actions"
  pool_description      = "OIDC identities for ${var.github_repository}."
  provider_id           = "EXISTING_WEBSITE_PROVIDER_ID"
  provider_display_name = "GitHub Actions"
  attribute_mapping = {
    "google.subject"        = "assertion.sub"
    "attribute.repository"  = "assertion.repository"
    "attribute.environment" = "has(assertion.environment) ? assertion.environment : 'none'"
    "attribute.deployment"  = "(has(assertion.environment) ? assertion.environment : 'none') + '@' + assertion.ref"
  }
  attribute_condition = "assertion.repository == '${var.github_repository}'"

  service_accounts = merge(
    {
      bootstrap = {
        account_id   = "${local.prefix}-bootstrap"
        display_name = "GitHub bootstrap apply"
      }
    },
    { for env in keys(var.environments) : "plan-${env}" => {
      account_id   = "${local.prefix}-plan-${env}"
      display_name = "GitHub Terraform plan (${env})"
    } },
    { for env in keys(var.environments) : "deploy-${env}" => {
      account_id   = "${local.prefix}-deploy-${env}"
      display_name = "GitHub Terraform apply and image deploy (${env})"
    } },
    { for env in keys(var.environments) : "runtime-${env}" => {
      account_id   = "${local.prefix}-run-${env}"
      display_name = "Cloud Run runtime (${env})"
    } },
  )

  bindings = merge(
    {
      bootstrap = {
        account_key = "bootstrap"
        attribute   = "deployment"
        value       = "bootstrap@refs/heads/main"
      }
    },
    { for env in keys(var.environments) : "plan-${env}" => {
      account_key = "plan-${env}"
      attribute   = "environment"
      value       = env
    } },
    { for env, branch in var.environments : "deploy-${env}" => {
      account_key = "deploy-${env}"
      attribute   = "deployment"
      value       = "${env}@refs/heads/${branch}"
    } },
  )
}

module "registry" {
  source = "git::https://github.com/LeaveyDevelopers/platform-tf-modules.git//gcp/registry?ref=v1.0.0"

  project_id             = module.bootstrap.enabled_project_id
  location               = var.region
  repository_id          = local.prefix
  description            = "Website and API images built by GitHub Actions."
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
    for env in keys(var.environments) : env => {
      role   = "roles/artifactregistry.writer"
      member = module.github_identity.service_accounts["deploy-${env}"].member
    }
  }
}

module "bootstrap" {
  source = "git::https://github.com/LeaveyDevelopers/platform-tf-modules.git//gcp/bootstrap?ref=v1.0.0"

  services    = local.services
  bucket_name = var.state_bucket_name
  location    = var.region
  bucket_iam_members = merge(
    { for env in keys(var.environments) : "plan-${env}" => {
      role   = "roles/storage.objectViewer"
      member = module.github_identity.service_accounts["plan-${env}"].member
      condition = {
        title      = "${env}-state-read"
        expression = "resource.type == 'storage.googleapis.com/Bucket' || resource.name.startsWith('projects/_/buckets/${var.state_bucket_name}/objects/${env}/')"
      }
    } },
    { for env in keys(var.environments) : "deploy-${env}" => {
      role   = "roles/storage.objectAdmin"
      member = module.github_identity.service_accounts["deploy-${env}"].member
      condition = {
        title      = "${env}-state-write"
        expression = "resource.type == 'storage.googleapis.com/Bucket' || resource.name.startsWith('projects/_/buckets/${var.state_bucket_name}/objects/${env}/')"
      }
    } },
  )

  budget = var.billing_account_id == "" ? null : {
    billing_account_id = var.billing_account_id
    display_name       = "${local.prefix}-monthly"
    projects           = ["projects/${data.google_project.current.number}"]
    units              = tostring(var.monthly_budget_usd)
    iam_members = {
      bootstrap = {
        role   = "roles/billing.costsManager"
        member = module.github_identity.service_accounts["bootstrap"].member
      }
    }
  }
}
```

Keep the project IAM grants and `google_service_account_iam_member.deploy_acts_as_runtime` in the root. Keep each output name and replace only the references. Remove the original `local.state_bucket_resource` and `local.pool_principal_set` with their former callers.

| Original reference | Replacement |
| --- | --- |
| `google_iam_workload_identity_pool_provider.github.name` | `module.github_identity.provider_name` |
| `google_storage_bucket.terraform_state.name` | `module.bootstrap.bucket_name` |
| `google_artifact_registry_repository.images.repository_id` | `module.registry.repository_id` |
| `google_service_account.bootstrap` | `module.github_identity.service_accounts["bootstrap"]` |
| `google_service_account.plan[env]` | `module.github_identity.service_accounts["plan-${env}"]` |
| `google_service_account.deploy[env]` | `module.github_identity.service_accounts["deploy-${env}"]` |
| `google_service_account.runtime[env]` | `module.github_identity.service_accounts["runtime-${env}"]` |

In root resources keyed by environment, substitute `each.key` for `env` in the table. Use the two billing moves for states that managed billing resources. The API and registry IAM moves carry every existing key.

```hcl
moved {
  from = google_iam_workload_identity_pool.github
  to   = module.github_identity.google_iam_workload_identity_pool.this
}

moved {
  from = google_iam_workload_identity_pool_provider.github
  to   = module.github_identity.google_iam_workload_identity_pool_provider.this
}

moved {
  from = google_service_account.bootstrap
  to   = module.github_identity.google_service_account.this["bootstrap"]
}

moved {
  from = google_service_account_iam_member.bootstrap_wif
  to   = module.github_identity.google_service_account_iam_member.workload_identity["bootstrap"]
}

moved {
  from = google_service_account.plan["prod"]
  to   = module.github_identity.google_service_account.this["plan-prod"]
}

moved {
  from = google_service_account.plan["staging"]
  to   = module.github_identity.google_service_account.this["plan-staging"]
}

moved {
  from = google_service_account.deploy["prod"]
  to   = module.github_identity.google_service_account.this["deploy-prod"]
}

moved {
  from = google_service_account.deploy["staging"]
  to   = module.github_identity.google_service_account.this["deploy-staging"]
}

moved {
  from = google_service_account.runtime["prod"]
  to   = module.github_identity.google_service_account.this["runtime-prod"]
}

moved {
  from = google_service_account.runtime["staging"]
  to   = module.github_identity.google_service_account.this["runtime-staging"]
}

moved {
  from = google_service_account_iam_member.plan_wif["prod"]
  to   = module.github_identity.google_service_account_iam_member.workload_identity["plan-prod"]
}

moved {
  from = google_service_account_iam_member.plan_wif["staging"]
  to   = module.github_identity.google_service_account_iam_member.workload_identity["plan-staging"]
}

moved {
  from = google_service_account_iam_member.deploy_wif["prod"]
  to   = module.github_identity.google_service_account_iam_member.workload_identity["deploy-prod"]
}

moved {
  from = google_service_account_iam_member.deploy_wif["staging"]
  to   = module.github_identity.google_service_account_iam_member.workload_identity["deploy-staging"]
}

moved {
  from = google_artifact_registry_repository.images
  to   = module.registry.google_artifact_registry_repository.this["repository"]
}

moved {
  from = google_artifact_registry_repository_iam_member.deploy_push
  to   = module.registry.google_artifact_registry_repository_iam_member.this
}

moved {
  from = google_project_service.enabled
  to   = module.bootstrap.google_project_service.enabled
}

moved {
  from = google_storage_bucket.terraform_state
  to   = module.bootstrap.google_storage_bucket.this
}

moved {
  from = google_storage_bucket_iam_member.plan_state["prod"]
  to   = module.bootstrap.google_storage_bucket_iam_member.this["plan-prod"]
}

moved {
  from = google_storage_bucket_iam_member.plan_state["staging"]
  to   = module.bootstrap.google_storage_bucket_iam_member.this["plan-staging"]
}

moved {
  from = google_storage_bucket_iam_member.deploy_state["prod"]
  to   = module.bootstrap.google_storage_bucket_iam_member.this["deploy-prod"]
}

moved {
  from = google_storage_bucket_iam_member.deploy_state["staging"]
  to   = module.bootstrap.google_storage_bucket_iam_member.this["deploy-staging"]
}

moved {
  from = google_billing_budget.monthly[0]
  to   = module.bootstrap.google_billing_budget.this["monthly"]
}

moved {
  from = google_billing_account_iam_member.bootstrap_budget[0]
  to   = module.bootstrap.google_billing_account_iam_member.this["bootstrap"]
}
```

## nexo-service/infra

Retain the existing variables and locals. Set `local.resource_prefix` to the common prefix already used by the deploy, API, and migrator accounts, the per-environment pool IDs, and both secret IDs. Copy the original provider ID into the marked input and replace `EXISTING_PREFIX` in the literal secret move destinations with the same prefix.

```hcl
locals {
  resource_prefix = "EXISTING_PREFIX"
}

module "github_identity" {
  source   = "git::https://github.com/LeaveyDevelopers/platform-tf-modules.git//gcp/github-identity?ref=v1.0.0"
  for_each = var.environments

  project_id        = var.project_id
  pool_id           = "${local.resource_prefix}-gh-${each.key}"
  pool_display_name = "Nexo GitHub ${each.key}"
  provider_id       = "EXISTING_NEXO_PROVIDER_ID"
  attribute_mapping = {
    "google.subject"                = "assertion.sub"
    "attribute.repository_id"       = "assertion.repository_id"
    "attribute.repository_owner_id" = "assertion.repository_owner_id"
    "attribute.ref"                 = "assertion.ref"
  }
  attribute_condition = join(" && ", [
    "assertion.repository_id == '${var.github_repository_id}'",
    "assertion.repository_owner_id == '${var.github_owner_id}'",
    "assertion.ref == 'refs/heads/${local.environment_branch[each.key]}'",
    "assertion.sub == 'repo:${local.github_repository_owner}@${var.github_owner_id}/${local.github_repository_name}@${var.github_repository_id}:environment:${each.key}'",
    "assertion.workflow_ref in ['${var.github_repository}/.github/workflows/release.yml@refs/heads/${local.environment_branch[each.key]}', '${var.github_repository}/.github/workflows/rollback.yml@refs/heads/${local.environment_branch[each.key]}']",
  ])

  service_accounts = {
    deploy = {
      account_id   = "${local.resource_prefix}-deploy-${each.key}"
      display_name = "GitHub deploy ${each.key}"
    }
    api = {
      account_id   = "${local.resource_prefix}-api-${each.key}"
      display_name = "Nexo API runtime ${each.key}"
    }
    migrator = {
      account_id   = "${local.resource_prefix}-migrator-${each.key}"
      display_name = "Nexo database migrator ${each.key}"
    }
  }
  bindings = {
    deploy = {
      account_key = "deploy"
      attribute   = "repository_id"
      value       = var.github_repository_id
    }
  }

  depends_on = [
    google_project_service.apis["iam.googleapis.com"],
    google_project_service.apis["sts.googleapis.com"],
  ]
}

module "registry" {
  source = "git::https://github.com/LeaveyDevelopers/platform-tf-modules.git//gcp/registry?ref=v1.0.0"

  project_id        = local.registry_project
  location          = var.region
  repository_id     = var.registry_repository
  description       = "Nexo service release images; deployed by immutable digest"
  create_repository = var.registry_project_id == null
  iam_repository    = var.registry_repository
  iam_members = merge(
    { for env in var.environments : env => {
      role   = "roles/artifactregistry.writer"
      member = "serviceAccount:${module.github_identity[env].service_accounts["deploy"].email}"
    } },
    {
      run = {
        role   = "roles/artifactregistry.reader"
        member = "serviceAccount:${google_project_service_identity.run.email}"
      }
    },
  )

  depends_on = [google_project_service.runtime_apis["artifactregistry.googleapis.com"]]
}

module "secrets" {
  source = "git::https://github.com/LeaveyDevelopers/platform-tf-modules.git//gcp/secrets?ref=v1.0.0"

  project_id = var.project_id
  secrets = merge(
    { for env in var.environments : "${local.resource_prefix}-${env}-database-url" => {} },
    { for env in var.environments : "${local.resource_prefix}-${env}-migrator-database-url" => {} },
  )
  accessor_members = merge(
    { for env in var.environments : "database-${env}" => {
      secret_id = "${local.resource_prefix}-${env}-database-url"
      member    = "serviceAccount:${module.github_identity[env].service_accounts["api"].email}"
    } },
    { for env in var.environments : "migrator-database-${env}" => {
      secret_id = "${local.resource_prefix}-${env}-migrator-database-url"
      member    = "serviceAccount:${module.github_identity[env].service_accounts["migrator"].email}"
    } },
  )

  depends_on = [google_project_service.runtime_apis["secretmanager.googleapis.com"]]
}
```

Keep API enablement, the `google-beta` Run service identity, Firebase IAM, service account user grants, and the Cloud Run project grants and custom role in the root. Update their references and the existing outputs as follows. Use `each.key` for `env` in root resources keyed by environment.

| Original reference | Replacement |
| --- | --- |
| `google_iam_workload_identity_pool_provider.github[env].name` | `module.github_identity[env].provider_name` |
| `google_service_account.deploy[env]` | `module.github_identity[env].service_accounts["deploy"]` |
| `google_service_account.api[env]` | `module.github_identity[env].service_accounts["api"]` |
| `google_service_account.migrator[env]` | `module.github_identity[env].service_accounts["migrator"]` |
| `google_secret_manager_secret.database[env].secret_id` | `module.secrets.secret_ids["${local.resource_prefix}-${env}-database-url"]` |
| `google_secret_manager_secret.migrator_database[env].secret_id` | `module.secrets.secret_ids["${local.resource_prefix}-${env}-migrator-database-url"]` |

Include the registry repository move for states that own the repository (`registry_project_id = null`). Keep both IAM moves in either registry mode. Use the per-environment moves for the environments present in the state.

```hcl
moved {
  from = google_iam_workload_identity_pool.github["staging"]
  to   = module.github_identity["staging"].google_iam_workload_identity_pool.this
}

moved {
  from = google_iam_workload_identity_pool_provider.github["staging"]
  to   = module.github_identity["staging"].google_iam_workload_identity_pool_provider.this
}

moved {
  from = google_service_account.deploy["staging"]
  to   = module.github_identity["staging"].google_service_account.this["deploy"]
}

moved {
  from = google_service_account.api["staging"]
  to   = module.github_identity["staging"].google_service_account.this["api"]
}

moved {
  from = google_service_account.migrator["staging"]
  to   = module.github_identity["staging"].google_service_account.this["migrator"]
}

moved {
  from = google_service_account_iam_member.github_impersonation["staging"]
  to   = module.github_identity["staging"].google_service_account_iam_member.workload_identity["deploy"]
}

moved {
  from = google_iam_workload_identity_pool.github["production"]
  to   = module.github_identity["production"].google_iam_workload_identity_pool.this
}

moved {
  from = google_iam_workload_identity_pool_provider.github["production"]
  to   = module.github_identity["production"].google_iam_workload_identity_pool_provider.this
}

moved {
  from = google_service_account.deploy["production"]
  to   = module.github_identity["production"].google_service_account.this["deploy"]
}

moved {
  from = google_service_account.api["production"]
  to   = module.github_identity["production"].google_service_account.this["api"]
}

moved {
  from = google_service_account.migrator["production"]
  to   = module.github_identity["production"].google_service_account.this["migrator"]
}

moved {
  from = google_service_account_iam_member.github_impersonation["production"]
  to   = module.github_identity["production"].google_service_account_iam_member.workload_identity["deploy"]
}

moved {
  from = google_artifact_registry_repository.images[0]
  to   = module.registry.google_artifact_registry_repository.this["repository"]
}

moved {
  from = google_artifact_registry_repository_iam_member.deploy_images
  to   = module.registry.google_artifact_registry_repository_iam_member.this
}

moved {
  from = google_artifact_registry_repository_iam_member.run_images
  to   = module.registry.google_artifact_registry_repository_iam_member.this["run"]
}

moved {
  from = google_secret_manager_secret.database["staging"]
  to   = module.secrets.google_secret_manager_secret.this["EXISTING_PREFIX-staging-database-url"]
}

moved {
  from = google_secret_manager_secret.migrator_database["staging"]
  to   = module.secrets.google_secret_manager_secret.this["EXISTING_PREFIX-staging-migrator-database-url"]
}

moved {
  from = google_secret_manager_secret_iam_member.database_reader["staging"]
  to   = module.secrets.google_secret_manager_secret_iam_member.accessor["database-staging"]
}

moved {
  from = google_secret_manager_secret_iam_member.migrator_database_reader["staging"]
  to   = module.secrets.google_secret_manager_secret_iam_member.accessor["migrator-database-staging"]
}

moved {
  from = google_secret_manager_secret.database["production"]
  to   = module.secrets.google_secret_manager_secret.this["EXISTING_PREFIX-production-database-url"]
}

moved {
  from = google_secret_manager_secret.migrator_database["production"]
  to   = module.secrets.google_secret_manager_secret.this["EXISTING_PREFIX-production-migrator-database-url"]
}

moved {
  from = google_secret_manager_secret_iam_member.database_reader["production"]
  to   = module.secrets.google_secret_manager_secret_iam_member.accessor["database-production"]
}

moved {
  from = google_secret_manager_secret_iam_member.migrator_database_reader["production"]
  to   = module.secrets.google_secret_manager_secret_iam_member.accessor["migrator-database-production"]
}
```
